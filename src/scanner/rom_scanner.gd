class_name RomScanner
## Finds ROM and disc files under a ROM root and works out which system each one is for.

const MAX_DEPTH := 4
const MAX_ENTRIES := 500
const SKIP_DIRS := [".git", "node_modules", "build", "target", "src", "__pycache__"]
const SKIP_DIR_PREFIXES := ["dlc", "update"]

const BY_EXT := {
	"nsp": "switch", "xci": "switch", "nca": "switch",
	"rvz": "wii", "wbfs": "wii", "wad": "wii",
	"gcm": "gamecube", "ciso": "gamecube",
	"nds": "ds",
	"sfc": "snes", "smc": "snes",
	"gba": "gba", "gb": "gb", "gbc": "gbc",
	"n64": "n64", "z64": "n64",
	"nes": "nes",
	"gen": "genesis", "smd": "genesis",
}
## Extensions whose system depends on the folder they're in. ".md" is also Markdown, so it only
## counts inside a Genesis/Mega Drive folder.
const BY_FOLDER_EXT := ["iso", "cso", "chd", "md"]


static func scan(root: String) -> Array[Game]:
	var games: Array[Game] = []
	if DirAccess.dir_exists_absolute(root):
		_walk(root.trim_suffix("/"), 0, games)
	return games


static func system_for(path: String) -> String:
	var ext := path.get_extension().to_lower()
	if BY_EXT.has(ext):
		return BY_EXT[ext]
	if ext in BY_FOLDER_EXT:
		var parts := path.get_base_dir().to_lower().split("/", false)
		parts.reverse()
		for part in parts:
			var s := _system_from_folder(part, ext)
			if s != "":
				return s
		return "unknown_iso" if ext in ["iso", "cso"] else ""  # .chd/.md outside a known folder: not a game
	return ""


static func _system_from_folder(folder: String, ext: String) -> String:
	if ext == "md":
		return "genesis" if ("genesis" in folder or "megadrive" in folder or "mega drive" in folder) else ""
	if ext == "chd":
		return "ps1" if ("ps1" in folder or "psx" in folder) else ""
	if "psp" in folder:
		return "psp"
	if "ps2" in folder:
		return "ps2"
	if "gamecube" in folder or folder == "gc" or folder == "ngc":
		return "gamecube"
	if "wii" in folder:
		return "wii"
	return ""


static func _walk(dir: String, depth: int, games: Array[Game]) -> void:
	var files := DirAccess.get_files_at(dir)
	var dirs := DirAccess.get_directories_at(dir)
	if depth > 0 and files.size() + dirs.size() > MAX_ENTRIES:
		return  # an unpacked dump, not a folder of games
	var nca_count := 0
	for f in files:
		if f.get_extension().to_lower() == "nca":
			nca_count += 1
	for f in files:
		var path := dir + "/" + f
		var system := system_for(path)
		if system == "":
			continue
		if f.get_extension().to_lower() == "nca" and nca_count > 1:
			continue
		games.append(_make_game(path, system))
	if depth >= MAX_DEPTH:
		return
	for d in dirs:
		if _skip_dir(d):
			continue
		_walk(dir + "/" + d, depth + 1, games)


static func _skip_dir(name: String) -> bool:
	if name.begins_with("."):
		return true
	var lower := name.to_lower()
	if lower in SKIP_DIRS:
		return true
	for p in SKIP_DIR_PREFIXES:
		if lower.begins_with(p):
			return true
	return false


static func _make_game(path: String, system: String) -> Game:
	var g := Game.new()
	g.source_path = path
	g.id = Game.make_id(path)
	g.title = TitleClean.clean(path.get_file())
	g.system = system
	if system == "switch":
		g.platform = Game.PLATFORM_SWITCH
	elif system == "unknown_iso":
		g.platform = Game.PLATFORM_UNKNOWN
	else:
		g.platform = Game.PLATFORM_RETRO
	g.launch = {"cmd": "", "args": PackedStringArray(), "cwd": path.get_base_dir()}
	return g
