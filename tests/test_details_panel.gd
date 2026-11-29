extends GutTest

var base := ""


func before_each() -> void:
	base = FakeTree.temp_base("details")
	FakeTree.remove(base)
	Paths.override_dir = base


func after_each() -> void:
	FakeTree.remove(base)
	Paths.override_dir = ""


func _games(n: int) -> Array[Game]:
	var out: Array[Game] = []
	for i in n:
		var g := Game.new()
		g.id = "g%d" % i
		g.title = "Game %d" % i
		g.platform = Game.PLATFORM_360
		out.append(g)
	return out


func test_format_play_time() -> void:
	assert_eq(DetailsPanel.format_play_time(0), "Never played")
	assert_eq(DetailsPanel.format_play_time(30), "Played under a minute")
	assert_eq(DetailsPanel.format_play_time(2700), "Played 45 m")
	assert_eq(DetailsPanel.format_play_time(11520), "Played 3 h 12 m")
	assert_eq(DetailsPanel.format_play_time(7200), "Played 2 h")


func test_format_ago() -> void:
	var now := 1764000000
	assert_eq(DetailsPanel.format_ago(now - 3600, now), "today")
	assert_eq(DetailsPanel.format_ago(now - 86400 - 10, now), "yesterday")
	assert_eq(DetailsPanel.format_ago(now - 5 * 86400 - 10, now), "5 days ago")
	assert_eq(DetailsPanel.format_ago(now - 40 * 86400, now), Time.get_date_string_from_unix_time(now - 40 * 86400))


func test_details_without_meta() -> void:
	var p := DetailsPanel.new()
	add_child_autofree(p)
	var g := _games(1)[0]
	p.show_game(g, {})
	assert_eq(p.title_text(), "Game 0")
	# No filler text: empty parts are simply left out.
	assert_eq(p.summary_text(), "")
	assert_eq(p.stats_text(), "")


func test_details_with_meta_and_history() -> void:
	var p := DetailsPanel.new()
	p.now = func() -> int: return 1764000000
	add_child_autofree(p)
	var g := _games(1)[0]
	g.play_seconds = 11520
	g.last_played = 1764000000 - 3600
	p.show_game(g, {"name": "Official Name", "summary": "A summary.", "first_release_year": 2012, "developer": "Dev Co"})
	assert_eq(p.title_text(), "Official Name")
	assert_eq(p.subtitle_text(), "2012 · Dev Co")
	assert_eq(p.summary_text(), "A summary.")
	assert_eq(p.stats_text(), "Played 3 h 12 m · Last played today")


func test_details_user_title_beats_meta_name() -> void:
	var p := DetailsPanel.new()
	add_child_autofree(p)
	var g := _games(1)[0]
	g.overrides["title"] = "My Title"
	p.show_game(g, {"name": "Official Name"})
	assert_eq(p.title_text(), "My Title")


func test_details_missing_game() -> void:
	var p := DetailsPanel.new()
	add_child_autofree(p)
	var g := _games(1)[0]
	g.missing = true
	p.show_game(g, {})
	assert_string_contains(p.stats_text(), "Files not found")


func test_missing_game_says_so_even_without_history() -> void:
	var p := DetailsPanel.new()
	add_child_autofree(p)
	var g := _games(1)[0]
	g.missing = true
	p.show_game(g, {})
	assert_eq(p.stats_text(), "Files not found")


func test_year_from_json_has_no_decimal() -> void:
	# Years read back from meta.json are floats.
	var p := DetailsPanel.new()
	add_child_autofree(p)
	p.show_game(_games(1)[0], {"first_release_year": 2005.0, "developer": "Studio"})
	assert_eq(p.subtitle_text(), "2005 · Studio")
