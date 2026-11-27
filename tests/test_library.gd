extends GutTest

var base := ""


func before_each() -> void:
	base = FakeTree.temp_base("library")
	FakeTree.remove(base)
	DirAccess.make_dir_recursive_absolute(base)


func after_each() -> void:
	FakeTree.remove(base)


func _game(path: String, title: String, platform := Game.PLATFORM_PC) -> Game:
	var g := Game.new()
	g.source_path = path
	g.id = Game.make_id(path)
	g.title = title
	g.platform = platform
	g.launch = {"cmd": path + "/play.sh", "args": PackedStringArray(), "cwd": path}
	return g


func _found(games: Array) -> Array[Game]:
	var out: Array[Game] = []
	out.assign(games)
	return out


func test_new_games_added() -> void:
	var lib := Library.new()
	lib.merge_scan(_found([_game("/a", "A"), _game("/b", "B")]))
	assert_eq(lib.games.size(), 2)


func test_rescan_keeps_overrides_and_history() -> void:
	var lib := Library.new()
	lib.merge_scan(_found([_game("/a", "A")]))
	var g: Game = lib.games[Game.make_id("/a")]
	g.overrides = {"title": "Mine"}
	g.igdb_id = 7
	g.hidden = true
	g.play_seconds = 99
	g.last_played = 5
	lib.merge_scan(_found([_game("/a", "A renamed", Game.PLATFORM_360)]))
	g = lib.games[Game.make_id("/a")]
	assert_eq(g.title, "A renamed")
	assert_eq(g.platform, Game.PLATFORM_360)
	assert_eq(g.effective("title"), "Mine")
	assert_eq(g.igdb_id, 7)
	assert_true(g.hidden)
	assert_eq(g.play_seconds, 99)
	assert_eq(g.last_played, 5)


func test_vanished_marked_missing_not_deleted() -> void:
	var lib := Library.new()
	lib.merge_scan(_found([_game("/a", "A"), _game("/b", "B")]))
	lib.merge_scan(_found([_game("/a", "A")]))
	assert_eq(lib.games.size(), 2)
	assert_true(lib.games[Game.make_id("/b")].missing)
	assert_false(lib.games[Game.make_id("/a")].missing)


func test_reappearing_unmarked() -> void:
	var lib := Library.new()
	lib.merge_scan(_found([_game("/b", "B")]))
	lib.merge_scan(_found([]))
	lib.merge_scan(_found([_game("/b", "B")]))
	assert_false(lib.games[Game.make_id("/b")].missing)


func test_manual_survives_rescan() -> void:
	FakeTree.make(base, {"thing.sh": ""})
	var lib := Library.new()
	var g := lib.add_manual(base + "/thing.sh", "Thing", Game.PLATFORM_PC)
	assert_true(g.overrides.get("manual", false))
	assert_eq(g.launch["cmd"], base + "/thing.sh")
	lib.merge_scan(_found([]))
	assert_false(lib.games[g.id].missing)
	DirAccess.remove_absolute(base + "/thing.sh")
	lib.merge_scan(_found([]))
	assert_true(lib.games[g.id].missing)


func test_manual_rom_gets_system() -> void:
	FakeTree.make(base, {"Hollow Knight.nsp": "x"})
	var g := Library.new().add_manual(base + "/Hollow Knight.nsp", "Hollow Knight", Game.PLATFORM_SWITCH)
	assert_eq(g.system, "switch")
	assert_eq(g.launch["cmd"], "")


func test_remove() -> void:
	var lib := Library.new()
	lib.merge_scan(_found([_game("/a", "A")]))
	lib.remove(Game.make_id("/a"))
	assert_eq(lib.games.size(), 0)


func test_by_platform_sorted_and_hidden() -> void:
	var lib := Library.new()
	lib.merge_scan(_found([_game("/c", "charlie"), _game("/a", "Alpha"), _game("/b", "bravo"), _game("/s", "S", Game.PLATFORM_SWITCH)]))
	lib.games[Game.make_id("/b")].hidden = true
	var titles := lib.by_platform(Game.PLATFORM_PC, false).map(func(g): return g.effective("title"))
	assert_eq(titles, ["Alpha", "charlie"])
	assert_eq(lib.by_platform(Game.PLATFORM_PC, true).size(), 3)


func test_recent_order_and_limit() -> void:
	var lib := Library.new()
	var found := []
	for i in 12:
		found.append(_game("/g%d" % i, "G%d" % i))
	found.append(_game("/never", "Never"))
	lib.merge_scan(_found(found))
	for i in 12:
		lib.games[Game.make_id("/g%d" % i)].last_played = 1000 + i
	var recent := lib.recent()
	assert_eq(recent.size(), 10)
	assert_eq(recent[0].title, "G11")
	assert_eq(recent[9].title, "G2")


func test_platforms_present_order_and_hidden() -> void:
	var lib := Library.new()
	lib.merge_scan(_found([_game("/p", "P"), _game("/x", "X", Game.PLATFORM_360), _game("/s", "S", Game.PLATFORM_SWITCH), _game("/u", "U", Game.PLATFORM_UNKNOWN)]))
	lib.games[Game.make_id("/s")].hidden = true
	assert_eq(Array(lib.platforms_present(false)), [Game.PLATFORM_360, Game.PLATFORM_PC, Game.PLATFORM_UNKNOWN])
	assert_eq(Array(lib.platforms_present(true)), [Game.PLATFORM_360, Game.PLATFORM_SWITCH, Game.PLATFORM_PC, Game.PLATFORM_UNKNOWN])


func test_overridden_platform_used_for_grouping() -> void:
	var lib := Library.new()
	lib.merge_scan(_found([_game("/p", "P")]))
	lib.games[Game.make_id("/p")].overrides["platform"] = Game.PLATFORM_RETRO
	assert_eq(lib.by_platform(Game.PLATFORM_RETRO, false).size(), 1)
	assert_eq(Array(lib.platforms_present(false)), [Game.PLATFORM_RETRO])


func test_save_load_round_trip() -> void:
	var lib := Library.new()
	lib.merge_scan(_found([_game("/a", "A")]))
	lib.games[Game.make_id("/a")].play_seconds = 42
	assert_eq(lib.save_to(base + "/library.json"), OK)
	var back := Library.load_from(base + "/library.json")
	assert_eq(back.games[Game.make_id("/a")].play_seconds, 42)
	assert_false(back.recovered)


func test_corrupt_library_loads_empty() -> void:
	FakeTree.make(base, {"library.json": "{nope"})
	var lib := Library.load_from(base + "/library.json")
	assert_eq(lib.games.size(), 0)


func test_corrupt_library_recovers_from_backup() -> void:
	var lib := Library.new()
	lib.merge_scan(_found([_game("/a", "A")]))
	lib.save_to(base + "/library.json")
	lib.save_to(base + "/library.json")
	FakeTree.make(base, {"library.json": "{nope"})
	var back := Library.load_from(base + "/library.json")
	assert_eq(back.games.size(), 1)
	assert_true(back.recovered)


func test_rescan_uses_config_roots() -> void:
	FakeTree.make(base, {"games/Stardew/play.sh": "", "roms/psp/x.iso": "x"})
	var c := Config.new()
	c.game_roots = PackedStringArray([base + "/games"])
	c.rom_roots = PackedStringArray([base + "/roms"])
	var lib := Library.new()
	lib.rescan(c)
	assert_eq(lib.games.size(), 2)


func test_rescan_never_lists_blades_itself() -> void:
	var c := Config.new()
	c.game_roots = PackedStringArray([ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()])
	c.rom_roots = PackedStringArray()
	var lib := Library.new()
	lib.rescan(c)
	for g in lib.games.values():
		assert_ne(g.source_path, ProjectSettings.globalize_path("res://").trim_suffix("/"))
