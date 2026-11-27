class_name Game
extends RefCounted
## One game in the library. Scanned fields are refreshed on every rescan; the user's edits live
## in `overrides` and always win (see effective()).

const PLATFORM_360 := "Xbox 360"
const PLATFORM_PS3 := "PS3"
const PLATFORM_SWITCH := "Switch"
const PLATFORM_PC := "PC & Native"
const PLATFORM_RETRO := "Retro"
const PLATFORM_UNKNOWN := "Unknown"

var id := ""
var title := ""
var platform := PLATFORM_PC
## ROM system key such as "psp", "wii", "switch"; empty for script/folder games.
var system := ""
var source_path := ""
## {"cmd": String, "args": PackedStringArray, "cwd": String}
var launch := {}
var title_id := ""
## 0 means not matched yet.
var igdb_id := 0
var hidden := false
var missing := false
var play_seconds := 0
var last_played := 0
var overrides := {}


static func make_id(path: String) -> String:
	return path.sha256_text().substr(0, 16)


func effective(field: String):
	if overrides.has(field):
		return overrides[field]
	return get(field)


func to_dict() -> Dictionary:
	return {
		"id": id,
		"title": title,
		"platform": platform,
		"system": system,
		"source_path": source_path,
		"launch": {
			"cmd": str(launch.get("cmd", "")),
			"args": Array(PackedStringArray(launch.get("args", PackedStringArray()))),
			"cwd": str(launch.get("cwd", "")),
		},
		"title_id": title_id,
		"igdb_id": igdb_id,
		"hidden": hidden,
		"missing": missing,
		"play_seconds": play_seconds,
		"last_played": last_played,
		"overrides": overrides.duplicate(true),
	}


static func from_dict(d: Dictionary) -> Game:
	var g := Game.new()
	g.id = str(d.get("id", ""))
	g.title = str(d.get("title", ""))
	g.platform = str(d.get("platform", PLATFORM_PC))
	g.system = str(d.get("system", ""))
	g.source_path = str(d.get("source_path", ""))
	var l: Dictionary = d.get("launch", {}) if typeof(d.get("launch")) == TYPE_DICTIONARY else {}
	g.launch = {
		"cmd": str(l.get("cmd", "")),
		"args": PackedStringArray(l.get("args", [])),
		"cwd": str(l.get("cwd", "")),
	}
	g.title_id = str(d.get("title_id", ""))
	g.igdb_id = int(d.get("igdb_id", 0))
	g.hidden = bool(d.get("hidden", false))
	g.missing = bool(d.get("missing", false))
	g.play_seconds = int(d.get("play_seconds", 0))
	g.last_played = int(d.get("last_played", 0))
	g.overrides = d.get("overrides", {}) if typeof(d.get("overrides")) == TYPE_DICTIONARY else {}
	return g
