extends GutTest


func _fixture(name: String) -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/igdb/" + name))


func _game(platform: String, system := "") -> Game:
	var g := Game.new()
	g.platform = platform
	g.system = system
	return g


func test_query_has_platform_filter() -> void:
	var q := IgdbParse.search_query("GTA V", 12)
	assert_true(q.begins_with("search \"GTA V\"; fields name,summary,first_release_date,cover.image_id,"))
	assert_string_contains(q, "involved_companies.developer,involved_companies.publisher,involved_companies.company.name,platforms;")
	assert_string_contains(q, "where platforms = (12);")
	assert_true(q.ends_with("limit 10;"))


func test_query_without_platform() -> void:
	assert_false("where" in IgdbParse.search_query("X", 0))


func test_query_escapes_quotes() -> void:
	assert_string_contains(IgdbParse.search_query("The \"Best\" \\ Game", 0), "search \"The \\\"Best\\\" \\\\ Game\";")


func test_id_query() -> void:
	assert_string_contains(IgdbParse.id_query(900), "where id = 900;")
	assert_true(IgdbParse.id_query(900).begins_with("fields name,summary"))


func test_exact_name_wins_over_first() -> void:
	var best := IgdbParse.pick_best(_fixture("search_lego_batman2.json"), "LEGO Batman 2 - DC Super Heroes")
	assert_eq(int(best["id"]), 900)


func test_falls_back_to_first() -> void:
	var best := IgdbParse.pick_best(_fixture("search_lego_batman2.json"), "Lego Batman 2")
	assert_eq(int(best["id"]), 901)


func test_empty_results() -> void:
	assert_eq_deep(IgdbParse.pick_best(_fixture("search_no_results.json"), "x"), {})


func test_to_meta_developer_publisher_year() -> void:
	var m := IgdbParse.to_meta(_fixture("search_lego_batman2.json")[1])
	assert_eq(m["igdb_id"], 900)
	assert_eq(m["name"], "LEGO Batman 2: DC Super Heroes")
	assert_eq(m["summary"], "Sample summary written for tests.")
	assert_eq(m["first_release_year"], 2012)
	assert_eq(m["developer"], "Sample Dev Studio")
	assert_eq(m["publisher"], "Sample Publisher")
	assert_eq(m["cover_image_id"], "co1abc")


func test_to_meta_missing_fields() -> void:
	var m := IgdbParse.to_meta({"id": 3, "name": "Bare"})
	assert_eq(m["first_release_year"], 0)
	assert_eq(m["developer"], "")
	assert_eq(m["cover_image_id"], "")
	assert_eq(m["summary"], "")


func test_cover_url() -> void:
	assert_eq(IgdbParse.cover_url("co1abc"), "https://images.igdb.com/igdb/image/upload/t_cover_big_2x/co1abc.jpg")
	assert_eq(IgdbParse.cover_url("co1abc", "t_cover_small"), "https://images.igdb.com/igdb/image/upload/t_cover_small/co1abc.jpg")


func test_platform_id_by_system() -> void:
	assert_eq(IgdbParse.platform_id(_game(Game.PLATFORM_RETRO, "psp")), 38)
	assert_eq(IgdbParse.platform_id(_game(Game.PLATFORM_360)), 12)
	assert_eq(IgdbParse.platform_id(_game(Game.PLATFORM_SWITCH, "switch")), 130)
	assert_eq(IgdbParse.platform_id(_game(Game.PLATFORM_PC)), 0)
	assert_eq(IgdbParse.platform_id(_game(Game.PLATFORM_UNKNOWN, "unknown_iso")), 0)
