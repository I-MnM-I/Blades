class_name FolderScanner
## Finds games among the direct subfolders of a game root (see the spec, "Game folders").
## A folder is a game when it has blades.toml, recomp.toml with a usable launcher, play.sh,
## run.sh or a run-*.sh script. Anything else (tools, source projects) is skipped.

const SKIP_SCRIPT_WORDS := ["renderdoc", "debug", "test"]


## `exclude` lists folders that are never games (Blades' own folder).
static func scan(root: String, exclude := PackedStringArray()) -> Array[Game]:
	var games: Array[Game] = []
	if not DirAccess.dir_exists_absolute(root):
		return games
	var names := Array(DirAccess.get_directories_at(root))
	names.sort()
	for name in names:
		var folder: String = root.trim_suffix("/") + "/" + name
		if name.begins_with(".") or folder in exclude or is_blades_folder(folder):
			continue
		var g := scan_folder(folder)
		if g != null:
			games.append(g)
	return games


## Returns the game in `folder`, or null if the folder isn't one.
static func scan_folder(folder: String) -> Game:
	var recomp := _read_toml(folder + "/recomp.toml")
	var blades := _read_toml(folder + "/blades.toml")
	var g := Game.new()
	g.source_path = folder
	g.id = Game.make_id(folder)
	g.title = str(recomp.get("name", folder.get_file()))
	g.title_id = str(recomp.get("title_id", ""))
	match str(recomp.get("platform", "")).to_lower():
		"360": g.platform = Game.PLATFORM_360
		"ps3": g.platform = Game.PLATFORM_PS3
		_: g.platform = Game.PLATFORM_PC

	var script := ""
	var launcher := str(recomp.get("launcher", ""))
	if launcher != "" and FileAccess.file_exists(folder + "/" + launcher):
		script = folder + "/" + launcher
	if script == "":
		script = _find_script(folder)
	if script != "":
		g.launch = {"cmd": script, "args": PackedStringArray(), "cwd": folder}

	if blades.has("title"):
		g.title = str(blades["title"])
	if blades.has("platform"):
		g.platform = str(blades["platform"])
	if blades.has("launch"):
		# A command string from blades.toml is run as-is by the shell, inside the folder.
		g.launch = {"cmd": str(blades["launch"]), "args": PackedStringArray(), "cwd": folder, "shell": true}

	if g.launch.is_empty():
		return null
	return g


## True for a copy of Blades itself (paths can't be compared reliably: /home vs /var/home).
static func is_blades_folder(folder: String) -> bool:
	var p := folder + "/project.godot"
	return FileAccess.file_exists(p) and "config/name=\"Blades\"" in FileAccess.get_file_as_string(p)


static func _find_script(folder: String) -> String:
	for name in ["play.sh", "run.sh"]:
		if FileAccess.file_exists(folder + "/" + name):
			return folder + "/" + name
	var candidates := []
	for f in DirAccess.get_files_at(folder):
		if f.begins_with("run-") and f.ends_with(".sh") and not _has_skip_word(f):
			candidates.append(f)
	if candidates.is_empty():
		return ""
	candidates.sort()
	return folder + "/" + candidates[0]


static func _has_skip_word(file_name: String) -> bool:
	var lower := file_name.to_lower()
	for w in SKIP_SCRIPT_WORDS:
		if w in lower:
			return true
	return false


static func _read_toml(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	return TomlLite.parse(FileAccess.get_file_as_string(path))
