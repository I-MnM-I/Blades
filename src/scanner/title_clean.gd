class_name TitleClean
## Turns file names into readable titles, and titles into keys for matching.


static func clean(name: String) -> String:
	var s := name
	var ext := s.get_extension()
	if ext != "" and RegEx.create_from_string("^[A-Za-z0-9]{1,4}$").search(ext):
		s = s.get_basename()
	s = RegEx.create_from_string("\\([^)]*\\)|\\[[^\\]]*\\]").sub(s, " ", true)
	s = s.replace("_", " ")
	s = RegEx.create_from_string("\\s+").sub(s, " ", true)
	return s.strip_edges()


## Lowercase letters and digits only, so "LEGO Batman 2: DC" and "lego batman 2 dc" match.
static func normalise(title: String) -> String:
	var out := ""
	for c in title.to_lower():
		var code := c.unicode_at(0)
		if (code >= 48 and code <= 57) or (code >= 97 and code <= 122) or code > 127:
			out += c
	return out
