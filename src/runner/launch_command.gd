class_name LaunchCommand
## Builds the process to start for a game. Everything runs through bash so the game starts in
## its own folder and its output goes to cache/<id>/last-run.log. Inside the Godot flatpak the
## command is passed to the host with flatpak-spawn --host.


static func build(game: Game, config: Config, sandboxed: bool) -> Dictionary:
	var cwd := str(game.launch.get("cwd", game.source_path.get_base_dir()))
	var cmd := ""
	var verbatim := ""
	if game.overrides.has("launch") and str(game.overrides["launch"]) != "":
		verbatim = str(game.overrides["launch"])
	elif game.launch.get("shell", false):
		verbatim = str(game.launch.get("cmd", ""))
	if verbatim != "":
		cmd = verbatim  # run as written, see the { ... } group below
	elif game.system != "":
		if not FileAccess.file_exists(game.source_path):
			return _error("File not found: " + game.source_path)
		var key := str(game.overrides.get("emulator", game.system))
		var template := str(config.emulators.get(key, ""))
		if template == "":
			return _error("No emulator set for %s. Choose one in System." % game.system)
		cmd = template.replace("{path}", q(game.source_path)).replace("{core_dir}", q(Paths.expand(config.retroarch_core_dir)))
	else:
		var script := str(game.launch.get("cmd", ""))
		if script == "" or not FileAccess.file_exists(script):
			return _error("File not found: " + (script if script != "" else game.source_path))
		cmd = q(script)
		for a in game.launch.get("args", PackedStringArray()):
			cmd += " " + q(a)
	var log := Paths.cache_dir(game.id) + "/last-run.log"
	var line := ""
	if verbatim != "":
		# A user-written command may contain ; | && so it runs as a group with all output logged.
		line = "cd %s && { %s\n} >> %s 2>&1" % [q(cwd), verbatim, q(log)]
	else:
		line = "cd %s && exec %s >> %s 2>&1" % [q(cwd), cmd, q(log)]
	if sandboxed:
		return {"ok": true, "error": "", "program": "flatpak-spawn", "args": PackedStringArray(["--host", "bash", "-c", line])}
	return {"ok": true, "error": "", "program": "bash", "args": PackedStringArray(["-c", line])}


## POSIX shell single-quoting.
static func q(s: String) -> String:
	return "'" + s.replace("'", "'\\''") + "'"


static func is_sandboxed() -> bool:
	return FileAccess.file_exists("/.flatpak-info")


static func _error(message: String) -> Dictionary:
	return {"ok": false, "error": message, "program": "", "args": PackedStringArray()}
