class_name TomlLite
## Reads and writes the small subset of TOML that Blades and recomp.toml files use:
## comments, [tables] and [dotted.tables], strings, ints, floats, booleans and one-line arrays.
## Anything outside that subset makes parse() return {} with a warning.


static func parse(text: String) -> Dictionary:
	var root := {}
	var current := root
	var line_no := 0
	for raw in text.split("\n"):
		line_no += 1
		var line := _strip_comment(raw).strip_edges()
		if line.is_empty():
			continue
		if line.begins_with("["):
			if not line.ends_with("]") or line.begins_with("[["):
				return _fail(line_no, raw)
			var name := line.substr(1, line.length() - 2).strip_edges()
			if name.is_empty():
				return _fail(line_no, raw)
			current = root
			for part in name.split("."):
				part = part.strip_edges()
				if part.is_empty():
					return _fail(line_no, raw)
				if not current.has(part):
					current[part] = {}
				if typeof(current[part]) != TYPE_DICTIONARY:
					return _fail(line_no, raw)
				current = current[part]
			continue
		var eq := line.find("=")
		if eq <= 0:
			return _fail(line_no, raw)
		var key := line.substr(0, eq).strip_edges()
		if key.begins_with("\"") and key.ends_with("\"") and key.length() >= 2:
			key = key.substr(1, key.length() - 2)
		var result := _parse_value(line.substr(eq + 1).strip_edges())
		if not result[0]:
			return _fail(line_no, raw)
		current[key] = result[1]
	return root


static func dump(data: Dictionary) -> String:
	var out := PackedStringArray()
	_dump_table(data, "", out)
	return "\n".join(out) + "\n"


# --- parsing helpers ---

static func _fail(line_no: int, raw: String) -> Dictionary:
	push_warning("TomlLite: unsupported or invalid TOML on line %d" % line_no)  # never print the line: it may hold a secret
	return {}


## Removes a trailing "# comment" that is not inside a string.
static func _strip_comment(line: String) -> String:
	var in_str := false
	var i := 0
	while i < line.length():
		var c := line[i]
		if in_str and c == "\\":
			i += 2
			continue
		if c == "\"":
			in_str = not in_str
		elif c == "#" and not in_str:
			return line.substr(0, i)
		i += 1
	return line


## Returns [ok: bool, value].
static func _parse_value(s: String) -> Array:
	if s.is_empty():
		return [false, null]
	if s.begins_with("\""):
		var r := _parse_string(s, 0)
		if not r[0] or r[2] != s.length():
			return [false, null]
		return [true, r[1]]
	if s == "true":
		return [true, true]
	if s == "false":
		return [true, false]
	if s.begins_with("["):
		return _parse_array(s)
	var digits := s.replace("_", "")
	if digits.length() > 2 and digits[0] == "0" and digits[1] in "xob":
		var body := digits.substr(2)
		match digits[1]:
			"x":
				if body.is_valid_hex_number():
					return [true, body.hex_to_int()]
			"b":
				if RegEx.create_from_string("^[01]+$").search(body):
					return [true, body.bin_to_int()]
			"o":
				if RegEx.create_from_string("^[0-7]+$").search(body):
					var n := 0
					for c in body:
						n = n * 8 + int(c)
					return [true, n]
		return [false, null]
	if digits.is_valid_int():
		return [true, digits.to_int()]
	if s.is_valid_float():
		return [true, s.to_float()]
	return [false, null]


## Parses a "..." string starting at index `start`. Returns [ok, value, end_index].
static func _parse_string(s: String, start: int) -> Array:
	var out := ""
	var i := start + 1
	while i < s.length():
		var c := s[i]
		if c == "\\":
			if i + 1 >= s.length():
				return [false, null, i]
			var n := s[i + 1]
			match n:
				"n": out += "\n"
				"t": out += "\t"
				"\"": out += "\""
				"\\": out += "\\"
				_: return [false, null, i]
			i += 2
			continue
		if c == "\"":
			return [true, out, i + 1]
		out += c
		i += 1
	return [false, null, i]


static func _parse_array(s: String) -> Array:
	if not s.ends_with("]"):
		return [false, null]
	var items := []
	var i := 1
	var end := s.length() - 1
	while i < end:
		var c := s[i]
		if c == " " or c == "\t" or c == ",":
			i += 1
			continue
		if c == "\"":
			var r := _parse_string(s, i)
			if not r[0]:
				return [false, null]
			items.append(r[1])
			i = r[2]
			continue
		var j := i
		while j < end and s[j] != ",":
			j += 1
		var v := _parse_value(s.substr(i, j - i).strip_edges())
		if not v[0] or typeof(v[1]) == TYPE_ARRAY:
			return [false, null]
		items.append(v[1])
		i = j
	return [true, items]


# --- dumping helpers ---

static func _dump_table(data: Dictionary, prefix: String, out: PackedStringArray) -> void:
	var tables := []
	for key in data:
		var v = data[key]
		if typeof(v) == TYPE_DICTIONARY:
			tables.append(key)
		else:
			out.append("%s = %s" % [_key(key), _value(v)])
	for key in tables:
		var name: String = (prefix + "." + _key(key)) if prefix != "" else _key(key)
		if out.size() > 0:
			out.append("")
		out.append("[%s]" % name)
		_dump_table(data[key], name, out)


static func _key(k: String) -> String:
	var bare := RegEx.create_from_string("^[A-Za-z0-9_-]+$")
	return k if bare.search(k) else _quote(k)


static func _value(v) -> String:
	match typeof(v):
		TYPE_STRING, TYPE_STRING_NAME:
			return _quote(str(v))
		TYPE_BOOL:
			return "true" if v else "false"
		TYPE_INT:
			return str(v)
		TYPE_FLOAT:
			var f := str(v)
			return f if ("." in f or "e" in f) else f + ".0"
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY:
			var parts := PackedStringArray()
			for item in v:
				parts.append(_value(item))
			return "[" + ", ".join(parts) + "]"
	return _quote(str(v))


static func _quote(s: String) -> String:
	return "\"" + s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\t", "\\t") + "\""
