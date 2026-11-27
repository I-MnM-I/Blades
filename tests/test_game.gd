extends GutTest


func _full_game() -> Game:
	var g := Game.new()
	g.id = Game.make_id("/games/GTA V")
	g.title = "GTA V"
	g.platform = Game.PLATFORM_360
	g.system = ""
	g.source_path = "/games/GTA V"
	g.launch = {"cmd": "/games/GTA V/run-gtav.sh", "args": PackedStringArray(["-x"]), "cwd": "/games/GTA V"}
	g.title_id = "545408A7"
	g.igdb_id = 1020
	g.hidden = true
	g.missing = true
	g.play_seconds = 3600
	g.last_played = 1764000000
	g.overrides = {"title": "Grand Theft Auto V"}
	return g


func test_id_is_stable_and_16_hex() -> void:
	var a := Game.make_id("/games/GTA V")
	assert_eq(a, Game.make_id("/games/GTA V"))
	assert_ne(a, Game.make_id("/games/GTA IV"))
	assert_eq(a.length(), 16)
	assert_true(RegEx.create_from_string("^[0-9a-f]{16}$").search(a) != null)


func test_dict_round_trip() -> void:
	var g := _full_game()
	var back := Game.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	assert_eq_deep(back.to_dict(), g.to_dict())
	assert_eq(back.igdb_id, 1020)
	assert_eq(back.play_seconds, 3600)
	assert_true(back.hidden)


func test_effective_prefers_override() -> void:
	var g := _full_game()
	assert_eq(g.effective("title"), "Grand Theft Auto V")
	assert_eq(g.effective("platform"), Game.PLATFORM_360)
