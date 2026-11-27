class_name Library
extends RefCounted
## All known games, keyed by id. Rescans refresh scanned fields but never lose the user's edits,
## history or games that have gone missing.

## Order of platform blades (Recent and System are added by the UI).
const PLATFORM_ORDER := [
	Game.PLATFORM_360, Game.PLATFORM_PS3, Game.PLATFORM_SWITCH,
	Game.PLATFORM_PC, Game.PLATFORM_RETRO, Game.PLATFORM_UNKNOWN,
]
const SCANNED_FIELDS := ["title", "platform", "system", "launch", "title_id", "source_path"]

var games := {}
## True when the last load_from() had to use the backup file.
var recovered := false


static func load_from(path: String) -> Library:
	var lib := Library.new()
	var existed := FileAccess.file_exists(path)
	var data = AtomicFile.load_json(path)
	lib.recovered = existed and data != null and not FileAccess.file_exists(path)
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("games")) == TYPE_ARRAY:
		for d in data["games"]:
			if typeof(d) == TYPE_DICTIONARY:
				var g := Game.from_dict(d)
				if g.id != "":
					lib.games[g.id] = g
	return lib


func save_to(path: String) -> Error:
	var list := []
	for g in games.values():
		list.append(g.to_dict())
	return AtomicFile.save_json(path, {"version": 1, "games": list})


func merge_scan(found: Array[Game]) -> void:
	var seen := {}
	for g in found:
		seen[g.id] = true
		if games.has(g.id):
			var old: Game = games[g.id]
			for f in SCANNED_FIELDS:
				old.set(f, g.get(f))
			old.missing = false
		else:
			games[g.id] = g
	for id in games:
		var g: Game = games[id]
		if g.overrides.get("manual", false):
			g.missing = not FileAccess.file_exists(g.source_path)
		elif not seen.has(id):
			g.missing = true


func rescan(config: Config) -> void:
	var found: Array[Game] = []
	var own := PackedStringArray([ProjectSettings.globalize_path("res://").trim_suffix("/")])
	for root in config.game_roots:
		found.append_array(FolderScanner.scan(Paths.expand(root), own))
	for root in config.rom_roots:
		found.append_array(RomScanner.scan(Paths.expand(root)))
	merge_scan(found)


func add_manual(path: String, title: String, platform: String) -> Game:
	var g := Game.new()
	g.source_path = path
	g.id = Game.make_id(path)
	g.title = title
	g.platform = platform
	g.system = RomScanner.system_for(path)
	if g.system == "unknown_iso":
		g.system = ""
	var cmd := "" if g.system != "" else path
	g.launch = {"cmd": cmd, "args": PackedStringArray(), "cwd": path.get_base_dir()}
	g.overrides["manual"] = true
	games[g.id] = g
	return g


func remove(id: String) -> void:
	games.erase(id)


func by_platform(platform: String, include_hidden: bool) -> Array[Game]:
	var out: Array[Game] = []
	for g in games.values():
		if g.effective("platform") == platform and (include_hidden or not g.hidden):
			out.append(g)
	out.sort_custom(func(a, b): return str(a.effective("title")).naturalnocasecmp_to(str(b.effective("title"))) < 0)
	return out


func recent(limit: int = 10) -> Array[Game]:
	var out: Array[Game] = []
	for g in games.values():
		if g.last_played > 0:
			out.append(g)
	out.sort_custom(func(a, b): return a.last_played > b.last_played)
	return out.slice(0, limit)


func platforms_present(include_hidden: bool) -> PackedStringArray:
	var present := {}
	for g in games.values():
		if include_hidden or not g.hidden:
			present[g.effective("platform")] = true
	var out := PackedStringArray()
	for p in PLATFORM_ORDER:
		if present.has(p):
			out.append(p)
	return out
