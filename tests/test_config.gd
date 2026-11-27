extends GutTest

var dir := ""
var path := ""


func before_each() -> void:
	dir = ProjectSettings.globalize_path("user://test_tmp/config")
	DirAccess.make_dir_recursive_absolute(dir)
	path = dir + "/config.toml"


func after_each() -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)


func _write(text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_missing_file_gives_defaults() -> void:
	var c := Config.load_from(path)
	assert_eq(c.on_launch, "hide")
	assert_eq(c.rom_roots[0], "~/Emulation")
	assert_eq(Array(c.game_roots), ["~/Documents/Apps-Games", "~/Games"])
	assert_string_contains(c.emulators["psp"], "org.ppsspp.PPSSPP")
	assert_string_contains(c.emulators["switch"], "dev.eden_emu.eden")
	assert_string_contains(c.emulators["switch_alt"], "io.github.ryubing.Ryujinx")
	assert_string_contains(c.emulators["snes"], "snes9x_libretro.so")
	assert_eq(c.emulators["ps2"], "")
	assert_false(c.fullscreen)
	assert_almost_eq(c.volume, 0.6, 0.001)
	assert_eq(c.retroarch_core_dir, "~/.var/app/org.libretro.RetroArch/config/retroarch/cores")


func test_save_load_round_trip() -> void:
	var c := Config.load_from(path)
	c.igdb_client_id = "abc"
	c.igdb_client_secret = "s3cret"
	c.fullscreen = true
	c.on_launch = "stay"
	c.show_hidden = true
	c.volume = 0.25
	c.game_roots = PackedStringArray(["/a", "/b c"])
	c.emulators["psp"] = "my-psp {path}"
	assert_eq(c.save_to(path), OK)
	var d := Config.load_from(path)
	assert_eq(d.igdb_client_id, "abc")
	assert_eq(d.igdb_client_secret, "s3cret")
	assert_true(d.fullscreen)
	assert_eq(d.on_launch, "stay")
	assert_true(d.show_hidden)
	assert_almost_eq(d.volume, 0.25, 0.001)
	assert_eq(Array(d.game_roots), ["/a", "/b c"])
	assert_eq(d.emulators["psp"], "my-psp {path}")


func test_partial_file_keeps_other_defaults() -> void:
	_write("[ui]\nfullscreen = true\n")
	var c := Config.load_from(path)
	assert_true(c.fullscreen)
	assert_string_contains(c.emulators["wii"], "org.DolphinEmu.dolphin-emu")
	assert_eq(c.on_launch, "hide")


func test_invalid_on_launch_falls_back_to_hide() -> void:
	_write("[ui]\non_launch = \"explode\"\n")
	assert_eq(Config.load_from(path).on_launch, "hide")


func test_unreadable_file_gives_defaults() -> void:
	_write("this is [not toml")
	assert_eq(Config.load_from(path).on_launch, "hide")


func test_example_file_matches_defaults() -> void:
	var example := ProjectSettings.globalize_path("res://config.example.toml")
	var c := Config.load_from(example)
	assert_eq_deep(c.emulators, Config.new().emulators)
	assert_eq(c.igdb_client_id, "")


func test_unparseable_config_uses_backup_and_keeps_corrupt_copy() -> void:
	var good := Config.new()
	good.igdb_client_id = "keep-me"
	good.save_to(path)
	good.save_to(path)
	_write("[ui]\nroots = [\n\"multi-line\"\n]\n")
	var c := Config.load_from(path)
	assert_eq(c.igdb_client_id, "keep-me")
	assert_true(FileAccess.file_exists(path + ".corrupt"))
