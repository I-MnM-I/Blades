class_name Config
extends RefCounted
## User settings, stored in config.toml. Missing keys keep their defaults.

const ON_LAUNCH_VALUES := ["hide", "stay"]
const RA := "flatpak run org.libretro.RetroArch -L {core_dir}/%s_libretro.so {path}"

var game_roots := PackedStringArray(["~/Documents/Apps-Games", "~/Games"])
var rom_roots := PackedStringArray(["~/Emulation"])
var igdb_client_id := ""
var igdb_client_secret := ""
var fullscreen := false
var on_launch := "hide"
var show_hidden := false
var volume := 0.6
var retroarch_core_dir := "~/.var/app/org.libretro.RetroArch/config/retroarch/cores"
## System key -> command template. {path} is the game file, {core_dir} the RetroArch core folder.
var emulators := default_emulators()


static func default_emulators() -> Dictionary:
	return {
		"switch": "flatpak run dev.eden_emu.eden -g {path}",
		"switch_alt": "flatpak run io.github.ryubing.Ryujinx {path}",
		"wii": "flatpak run org.DolphinEmu.dolphin-emu -b -e {path}",
		"gamecube": "flatpak run org.DolphinEmu.dolphin-emu -b -e {path}",
		"psp": "flatpak run org.ppsspp.PPSSPP {path}",
		"ds": "flatpak run net.kuribo64.melonDS {path}",
		"ps2": "",
		"ps1": "",
		"snes": RA % "snes9x",
		"gba": RA % "mgba",
		"gb": RA % "gambatte",
		"gbc": RA % "gambatte",
		"n64": RA % "mupen64plus_next",
		"nes": RA % "nestopia",
		"genesis": RA % "genesis_plus_gx",
	}


static func load_from(path: String) -> Config:
	var c := Config.new()
	var text = AtomicFile.load_text(path)
	if text == null:
		return c
	var d := TomlLite.parse(text)
	if d.is_empty() and _has_content(text):
		# Unreadable: keep it as .corrupt for the user and fall back to the backup.
		DirAccess.rename_absolute(path, path + ".corrupt")
		var bak = AtomicFile.load_text(path + ".bak")
		d = TomlLite.parse(bak) if bak != null else {}
	var folders: Dictionary = _table(d, "folders")
	var igdb: Dictionary = _table(d, "igdb")
	var ui: Dictionary = _table(d, "ui")
	var ra: Dictionary = _table(d, "retroarch")
	var emus: Dictionary = _table(d, "emulators")
	if folders.get("game_roots") is Array:
		c.game_roots = PackedStringArray(folders["game_roots"])
	if folders.get("rom_roots") is Array:
		c.rom_roots = PackedStringArray(folders["rom_roots"])
	c.igdb_client_id = str(igdb.get("client_id", c.igdb_client_id))
	c.igdb_client_secret = str(igdb.get("client_secret", c.igdb_client_secret))
	c.fullscreen = bool(ui.get("fullscreen", c.fullscreen))
	c.show_hidden = bool(ui.get("show_hidden", c.show_hidden))
	c.volume = clampf(float(ui.get("volume", c.volume)), 0.0, 1.0)
	var ol := str(ui.get("on_launch", c.on_launch))
	c.on_launch = ol if ol in ON_LAUNCH_VALUES else "hide"
	c.retroarch_core_dir = str(ra.get("core_dir", c.retroarch_core_dir))
	for key in emus:
		c.emulators[key] = str(emus[key])
	return c


func save_to(path: String) -> Error:
	return AtomicFile.save_text(path, to_toml())


func to_toml() -> String:
	return TomlLite.dump({
		"folders": {"game_roots": Array(game_roots), "rom_roots": Array(rom_roots)},
		"igdb": {"client_id": igdb_client_id, "client_secret": igdb_client_secret},
		"ui": {"fullscreen": fullscreen, "on_launch": on_launch, "show_hidden": show_hidden, "volume": volume},
		"retroarch": {"core_dir": retroarch_core_dir},
		"emulators": emulators,
	})


static func _has_content(text: String) -> bool:
	for line in text.split("\n"):
		var l := line.strip_edges()
		if l != "" and not l.begins_with("#"):
			return true
	return false


static func _table(d: Dictionary, key: String) -> Dictionary:
	return d[key] if typeof(d.get(key)) == TYPE_DICTIONARY else {}
