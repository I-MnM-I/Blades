extends GutTest

var base := ""
var config: Config
var blade: SystemBlade
var rescans := 0


func before_each() -> void:
	base = FakeTree.temp_base("system")
	FakeTree.remove(base)
	DirAccess.make_dir_recursive_absolute(base)
	Paths.override_dir = base
	config = Config.new()
	rescans = 0
	blade = SystemBlade.new()
	blade.setup(config, func() -> int:
		rescans += 1
		return 7)
	add_child_autofree(blade)


func after_each() -> void:
	FakeTree.remove(base)
	Paths.override_dir = ""


func _saved() -> Config:
	return Config.load_from(Paths.config_path())


func test_changing_setting_saves_config() -> void:
	watch_signals(blade)
	blade.set_fullscreen(true)
	blade.set_on_launch("stay")
	blade.set_show_hidden(true)
	blade.set_volume(0.3)
	var c := _saved()
	assert_true(c.fullscreen)
	assert_eq(c.on_launch, "stay")
	assert_true(c.show_hidden)
	assert_almost_eq(c.volume, 0.3, 0.001)
	assert_signal_emit_count(blade, "settings_changed", 4)


func test_igdb_keys_saved_trimmed() -> void:
	blade.set_igdb(" id123 ", " sec ")
	var c := _saved()
	assert_eq(c.igdb_client_id, "id123")
	assert_eq(c.igdb_client_secret, "sec")


func test_switch_picker_swaps_template() -> void:
	assert_eq(blade.switch_emulator(), "Eden")
	blade.set_switch_emulator("Ryujinx")
	assert_string_contains(_saved().emulators["switch"], "io.github.ryubing.Ryujinx")
	assert_string_contains(_saved().emulators["switch_alt"], "dev.eden_emu.eden")
	assert_eq(blade.switch_emulator(), "Ryujinx")
	blade.set_switch_emulator("Ryujinx")
	assert_string_contains(_saved().emulators["switch"], "io.github.ryubing.Ryujinx")
	blade.set_switch_emulator("Eden")
	assert_string_contains(_saved().emulators["switch"], "dev.eden_emu.eden")


func test_add_and_remove_root() -> void:
	blade.add_root("games", "/data/My Games")
	blade.add_root("games", "/data/My Games")
	blade.add_root("roms", "/data/roms")
	var c := _saved()
	assert_eq(Array(c.game_roots), ["~/Documents/Apps-Games", "~/Games", "/data/My Games"])
	assert_has(Array(c.rom_roots), "/data/roms")
	blade.remove_root("games", "~/Games")
	assert_eq(Array(_saved().game_roots), ["~/Documents/Apps-Games", "/data/My Games"])


func test_home_paths_stored_with_tilde() -> void:
	blade.add_root("roms", OS.get_environment("HOME") + "/Roms")
	assert_has(Array(_saved().rom_roots), "~/Roms")


func test_set_emulator_command() -> void:
	blade.set_emulator("ps2", "flatpak run net.pcsx2.PCSX2 {path}")
	assert_eq(_saved().emulators["ps2"], "flatpak run net.pcsx2.PCSX2 {path}")


func test_secret_field_masked() -> void:
	assert_true(blade.secret_field().secret)
	assert_false(blade.id_field().secret)


func test_rescan_reports_count() -> void:
	blade.rescan()
	assert_eq(rescans, 1)
	assert_eq(blade.status_text(), "Found 7 games")


func test_unchanged_fields_do_not_save() -> void:
	blade.set_igdb("", "")
	blade.set_emulator("psp", config.emulators["psp"])
	assert_false(FileAccess.file_exists(Paths.config_path()))


func test_controls_use_the_blades_theme_not_godot_defaults() -> void:
	var t := blade.theme
	assert_not_null(t, "System blade has a theme")
	for type in ["Button", "LineEdit", "OptionButton"]:
		assert_true(t.has_stylebox("normal", type), "%s has its own normal style" % type)
	assert_true(t.has_stylebox("focus", "Button"), "Button has its own focus style")
	assert_true(t.has_stylebox("slider", "HSlider"), "HSlider has its own track")


func test_content_lines_up_with_the_blade_header() -> void:
	# The header text starts at the left of the blade content, so settings must not add their own indent.
	var margin := blade.get_child(0) as MarginContainer
	assert_eq(margin.get_theme_constant("margin_left"), 0)
