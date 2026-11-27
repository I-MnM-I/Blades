extends GutTest

var base := ""


func before_each() -> void:
	base = FakeTree.temp_base("roms")
	FakeTree.remove(base)


func after_each() -> void:
	FakeTree.remove(base)


func _titles(games: Array) -> Array:
	var t := []
	for g in games:
		t.append(g.title)
	t.sort()
	return t


func test_switch_files() -> void:
	FakeTree.make(base, {"Switch/Games/Hollow Knight.nsp": "x", "Switch/Games/Pokemon Sword (USA).xci": "x"})
	var games := RomScanner.scan(base)
	assert_eq(_titles(games), ["Hollow Knight", "Pokemon Sword"])
	for g in games:
		assert_eq(g.platform, Game.PLATFORM_SWITCH)
		assert_eq(g.system, "switch")
		assert_eq(g.source_path.get_extension() in ["nsp", "xci"], true)
		assert_eq(g.id, Game.make_id(g.source_path))


func test_wii_rvz() -> void:
	FakeTree.make(base, {"RetroArch/Wii/Dragon Ball Z - Budokai Tenkaichi 3 (USA) (Rev 1).rvz": "x"})
	var g: Game = RomScanner.scan(base)[0]
	assert_eq(g.system, "wii")
	assert_eq(g.platform, Game.PLATFORM_RETRO)
	assert_eq(g.title, "Dragon Ball Z - Budokai Tenkaichi 3")


func test_psp_iso_by_folder() -> void:
	FakeTree.make(base, {"PSPRoms/God of War - Ghost of Sparta (USA) (En,Fr,Es).iso": "x"})
	var g: Game = RomScanner.scan(base)[0]
	assert_eq(g.system, "psp")
	assert_eq(g.title, "God of War - Ghost of Sparta")


func test_iso_folder_rules() -> void:
	assert_eq(RomScanner.system_for("/e/GameCube/a.iso"), "gamecube")
	assert_eq(RomScanner.system_for("/e/ps2/b.iso"), "ps2")
	assert_eq(RomScanner.system_for("/e/Wii/c.iso"), "wii")
	assert_eq(RomScanner.system_for("/e/psx/d.chd"), "ps1")
	assert_eq(RomScanner.system_for("/e/stuff/e.chd"), "")
	assert_eq(RomScanner.system_for("/e/x.gba"), "gba")
	assert_eq(RomScanner.system_for("/e/x.txt"), "")


func test_unknown_iso() -> void:
	FakeTree.make(base, {"Discs/Mystery.iso": "x"})
	var g: Game = RomScanner.scan(base)[0]
	assert_eq(g.system, "unknown_iso")
	assert_eq(g.platform, Game.PLATFORM_UNKNOWN)


func test_ignores_dlc_and_update_folders() -> void:
	FakeTree.make(base, {"Switch/DLC's/Extra.nsp": "x", "Switch/Updates/Patch.nsp": "x", "Switch/Games/Real.nsp": "x"})
	assert_eq(_titles(RomScanner.scan(base)), ["Real"])


func test_skips_junk_dirs_and_respects_depth() -> void:
	var spec := {
		".git/a.nsp": "x",
		"tool/src/b.nsp": "x",
		"tool/build/c.nsp": "x",
		"a/b/c/d/e/f/deep.nsp": "x",
	}
	for i in 600:
		spec["Dump/file%d.bin" % i] = ""
	spec["Dump/inside.nsp"] = "x"
	FakeTree.make(base, spec)
	var start := Time.get_ticks_msec()
	var games := RomScanner.scan(base)
	assert_lt(Time.get_ticks_msec() - start, 2000)
	assert_eq(games.size(), 0)


func test_many_ncas_skipped_single_nca_kept() -> void:
	FakeTree.make(base, {"Unpacked/a.nca": "x", "Unpacked/b.nca": "x", "Single/Game.nca": "x"})
	assert_eq(_titles(RomScanner.scan(base)), ["Game"])


func test_missing_root_empty() -> void:
	assert_eq(RomScanner.scan(base + "/nope").size(), 0)


func test_markdown_is_not_a_genesis_rom() -> void:
	FakeTree.make(base, {"AnyPS5/docs/README.md": "# hi", "AnyPS5/INPUT_MAPPING.md": "x", "Genesis/Sonic.md": "x", "MegaDrive/Streets.md": "x"})
	assert_eq(_titles(RomScanner.scan(base)), ["Sonic", "Streets"])
