extends GutTest

var base := ""


func before_each() -> void:
	base = FakeTree.temp_base("folders")
	FakeTree.remove(base)


func after_each() -> void:
	FakeTree.remove(base)


func _by_title(games: Array) -> Dictionary:
	var out := {}
	for g in games:
		out[g.title] = g
	return out


func test_recomp_toml_folder() -> void:
	FakeTree.make(base, {
		"GTA V/recomp.toml": "name = \"GTA V\"\nplatform = \"360\"\ntitle_id = \"545408A7\"\nlauncher = \"run-gtav.sh\"\n",
		"GTA V/run-gtav.sh": "#!/bin/sh\n",
	})
	var games := FolderScanner.scan(base)
	assert_eq(games.size(), 1)
	var g: Game = games[0]
	assert_eq(g.title, "GTA V")
	assert_eq(g.platform, Game.PLATFORM_360)
	assert_eq(g.title_id, "545408A7")
	assert_eq(g.launch["cmd"], base + "/GTA V/run-gtav.sh")
	assert_eq(g.launch["cwd"], base + "/GTA V")
	assert_eq(g.source_path, base + "/GTA V")
	assert_eq(g.id, Game.make_id(base + "/GTA V"))


func test_ps3_platform() -> void:
	FakeTree.make(base, {
		"Spider Man 3/recomp.toml": "name = \"Spider-Man 3\"\nplatform = \"ps3\"\nlauncher = \"run.sh\"\n",
		"Spider Man 3/run.sh": "",
	})
	assert_eq(FolderScanner.scan(base)[0].platform, Game.PLATFORM_PS3)


func test_play_sh_beats_run_sh() -> void:
	FakeTree.make(base, {"Stardew/play.sh": "", "Stardew/run.sh": "", "Stardew/run-x.sh": ""})
	var g: Game = FolderScanner.scan(base)[0]
	assert_eq(g.launch["cmd"], base + "/Stardew/play.sh")
	assert_eq(g.title, "Stardew")
	assert_eq(g.platform, Game.PLATFORM_PC)


func test_skips_renderdoc_script() -> void:
	FakeTree.make(base, {"G/run-gtav.sh": "", "G/run-gtav-renderdoc.sh": "", "G/run-debug.sh": ""})
	assert_eq(FolderScanner.scan(base)[0].launch["cmd"], base + "/G/run-gtav.sh")


func test_several_run_scripts_pick_first_alphabetically() -> void:
	FakeTree.make(base, {"G/run-b.sh": "", "G/run-a.sh": ""})
	assert_eq(FolderScanner.scan(base)[0].launch["cmd"], base + "/G/run-a.sh")


func test_recomp_toml_missing_launcher_falls_back_to_scripts() -> void:
	FakeTree.make(base, {"S/recomp.toml": "name = \"Skate 3\"\nplatform = \"360\"\n", "S/play.sh": ""})
	var g: Game = FolderScanner.scan(base)[0]
	assert_eq(g.title, "Skate 3")
	assert_eq(g.launch["cmd"], base + "/S/play.sh")


func test_tool_folder_skipped() -> void:
	FakeTree.make(base, {"MasterKeys/Cargo.toml": "", "MasterKeys/README.md": "", "loose-file.txt": ""})
	assert_eq(FolderScanner.scan(base).size(), 0)


func test_blades_toml_overrides() -> void:
	FakeTree.make(base, {
		"Thing/play.sh": "",
		"Thing/blades.toml": "title = \"My Thing\"\nplatform = \"Retro\"\nlaunch = \"./start --fast\"\n",
	})
	var g: Game = FolderScanner.scan(base)[0]
	assert_eq(g.title, "My Thing")
	assert_eq(g.platform, Game.PLATFORM_RETRO)
	assert_eq(g.launch["cmd"], "./start --fast")
	assert_true(g.launch.get("shell", false))


func test_blades_toml_alone_makes_a_game() -> void:
	FakeTree.make(base, {"Horizon/blades.toml": "launch = \"./horizon.AppImage\"\n"})
	var g: Game = FolderScanner.scan(base)[0]
	assert_eq(g.title, "Horizon")


func test_missing_root_empty() -> void:
	assert_eq(FolderScanner.scan(base + "/nope").size(), 0)


func test_folder_name_with_colon() -> void:
	FakeTree.make(base, {
		"MC: Story Mode/recomp.toml": "name = \"Minecraft: Story Mode\"\nplatform = \"360\"\nlauncher = \"run-mcsm.sh\"\n",
		"MC: Story Mode/run-mcsm.sh": "",
	})
	var g: Game = FolderScanner.scan(base)[0]
	assert_eq(g.title, "Minecraft: Story Mode")
	assert_eq(g.launch["cmd"], base + "/MC: Story Mode/run-mcsm.sh")


func test_excluded_folder_skipped() -> void:
	FakeTree.make(base, {"Blades/run.sh": "", "Game/play.sh": ""})
	var games := FolderScanner.scan(base, PackedStringArray([base + "/Blades"]))
	assert_eq(games.size(), 1)
	assert_eq(games[0].title, "Game")


func test_blades_project_folder_skipped_by_marker() -> void:
	FakeTree.make(base, {"Launcher/run.sh": "", "Launcher/project.godot": "[application]\nconfig/name=\"Blades\"\n", "Other/run.sh": "", "Other/project.godot": "config/name=\"My Game\"\n"})
	var games := FolderScanner.scan(base)
	assert_eq(games.size(), 1)
	assert_eq(games[0].title, "Other")
