class_name Paths
## Where Blades keeps its data. Default: the project folder. `--data-dir=<path>` (after `--` on
## the command line) or `override_dir` (tests) change it.

static var override_dir := ""


static func expand(p: String) -> String:
	if p == "~":
		return OS.get_environment("HOME")
	if p.begins_with("~/"):
		return OS.get_environment("HOME") + p.substr(1)
	return p


static func data_dir() -> String:
	if override_dir != "":
		return override_dir
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--data-dir="):
			return expand(arg.substr("--data-dir=".length())).trim_suffix("/")
	return ProjectSettings.globalize_path("res://").trim_suffix("/")


static func cache_dir(game_id: String) -> String:
	return data_dir() + "/cache/" + game_id


static func config_path() -> String:
	return data_dir() + "/config.toml"


static func library_path() -> String:
	return data_dir() + "/library.json"
