extends GutTest

var base := ""


func before_each() -> void:
	base = FakeTree.temp_base("launch")
	FakeTree.remove(base)
	Paths.override_dir = base + "/data"


func after_each() -> void:
	FakeTree.remove(base)
	Paths.override_dir = ""


func _script_game(folder: String, script: String) -> Game:
	FakeTree.make(base, {folder + "/" + script: "#!/bin/sh\n"})
	return FolderScanner.scan_folder(base + "/" + folder)


func _rom_game(rel: String) -> Game:
	FakeTree.make(base, {rel: "x"})
	return RomScanner.scan(base)[0]


func test_script_game_command() -> void:
	var g := _script_game("GTA V", "run-gtav.sh")
	var r := LaunchCommand.build(g, Config.new(), false)
	assert_true(r["ok"])
	assert_eq(r["program"], "bash")
	assert_eq(r["args"][0], "-c")
	assert_string_contains(r["args"][1], "cd '%s/GTA V' && exec '%s/GTA V/run-gtav.sh'" % [base, base])
	assert_string_contains(r["args"][1], ">> '%s/last-run.log' 2>&1" % Paths.cache_dir(g.id))


func test_rom_uses_template() -> void:
	var g := _rom_game("PSPRoms/God of War.iso")
	var r := LaunchCommand.build(g, Config.new(), false)
	assert_true(r["ok"])
	assert_string_contains(r["args"][1], "exec flatpak run org.ppsspp.PPSSPP '%s/PSPRoms/God of War.iso'" % base)


func test_retroarch_core_dir_expanded() -> void:
	var g := _rom_game("snes/Game.sfc")
	var r := LaunchCommand.build(g, Config.new(), false)
	assert_string_contains(r["args"][1], "-L '%s/.var/app/org.libretro.RetroArch/config/retroarch/cores'/snes9x_libretro.so" % OS.get_environment("HOME"))


func test_emulator_override_key() -> void:
	var g := _rom_game("Switch/Hollow Knight.nsp")
	g.overrides["emulator"] = "switch_alt"
	var r := LaunchCommand.build(g, Config.new(), false)
	assert_string_contains(r["args"][1], "io.github.ryubing.Ryujinx")


func test_quotes_awkward_paths() -> void:
	assert_eq(LaunchCommand.q("/a/MC: Story Mode/it's.sh"), "'/a/MC: Story Mode/it'\\''s.sh'")
	var g := _script_game("MC: Story Mode", "run-it's here.sh")
	var r := LaunchCommand.build(g, Config.new(), false)
	var shell: String = r["args"][1].replace("exec ", "printf %s ").split(" >> ")[0]
	var out := []
	OS.execute("bash", ["-c", shell], out)
	assert_eq(out[0], base + "/MC: Story Mode/run-it's here.sh")


func test_wraps_with_flatpak_spawn_when_sandboxed() -> void:
	var g := _script_game("G", "play.sh")
	var r := LaunchCommand.build(g, Config.new(), true)
	assert_eq(r["program"], "flatpak-spawn")
	assert_eq(Array(r["args"]).slice(0, 3), ["--host", "bash", "-c"])
	assert_string_contains(r["args"][3], "exec '%s/G/play.sh'" % base)


func test_missing_template_error() -> void:
	var g := _rom_game("ps2/Game.iso")
	var r := LaunchCommand.build(g, Config.new(), false)
	assert_false(r["ok"])
	assert_eq(r["error"], "No emulator set for ps2. Choose one in System.")


func test_unknown_system_error() -> void:
	var g := _rom_game("Discs/Mystery.iso")
	assert_eq(LaunchCommand.build(g, Config.new(), false)["error"], "No emulator set for unknown_iso. Choose one in System.")


func test_missing_file_error() -> void:
	var g := _script_game("G", "play.sh")
	DirAccess.remove_absolute(base + "/G/play.sh")
	var r := LaunchCommand.build(g, Config.new(), false)
	assert_false(r["ok"])
	assert_eq(r["error"], "File not found: %s/G/play.sh" % base)


func test_override_launch_used_verbatim() -> void:
	var g := _script_game("G", "play.sh")
	g.overrides["launch"] = "./play.sh --fast | tee x"
	var r := LaunchCommand.build(g, Config.new(), false)
	assert_string_contains(r["args"][1], "cd '%s/G' && exec ./play.sh --fast | tee x >>" % base)


func test_shell_launch_from_blades_toml_verbatim() -> void:
	FakeTree.make(base, {"H/blades.toml": "launch = \"./horizon.AppImage --x\"\n"})
	var g := FolderScanner.scan_folder(base + "/H")
	var r := LaunchCommand.build(g, Config.new(), false)
	assert_true(r["ok"])
	assert_string_contains(r["args"][1], "exec ./horizon.AppImage --x >>")
