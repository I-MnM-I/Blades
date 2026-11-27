extends GutTest

var base := ""


func before_each() -> void:
	base = FakeTree.temp_base("caserow")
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


func _row(n: int) -> CaseRow:
	var r := CaseRow.new()
	add_child_autofree(r)
	r.show_games(_games(n))
	return r


func test_show_games_selects_first() -> void:
	var r := _row(3)
	assert_eq(r.case_count(), 3)
	assert_eq(r.selected_index, 0)
	assert_eq(r.selected_game().id, "g0")


func test_move_right_changes_selection_and_emits() -> void:
	var r := _row(3)
	watch_signals(r)
	r.select(r.selected_index + 1)
	assert_eq(r.selected_index, 1)
	assert_signal_emitted_with_parameters(r, "selection_changed", [r.selected_game()])
	assert_true(r.case_at(1).selected)
	assert_false(r.case_at(0).selected)


func test_select_clamps() -> void:
	var r := _row(3)
	r.select(10)
	assert_eq(r.selected_index, 2)
	r.select(-4)
	assert_eq(r.selected_index, 0)


func test_select_same_index_does_not_emit() -> void:
	var r := _row(3)
	watch_signals(r)
	r.select(0)
	assert_signal_not_emitted(r, "selection_changed")


func test_activate_emits_selected_game() -> void:
	var r := _row(2)
	r.select(1)
	watch_signals(r)
	r.activate()
	assert_signal_emitted_with_parameters(r, "activated", [r.selected_game()])


func test_empty_row() -> void:
	var r := _row(0)
	assert_null(r.selected_game())
	r.select(1)
	r.activate()
	assert_eq(r.selected_index, 0)


func test_show_games_keeps_selection_by_id() -> void:
	var r := _row(4)
	r.select(2)
	r.show_games(_games(4))
	assert_eq(r.selected_index, 2)


func test_neighbours_sit_back_and_angle_in() -> void:
	var r := _row(3)
	r.select(1, false)
	assert_gt(r.case_at(0).rest_yaw_deg, 0.0)
	assert_lt(r.case_at(2).rest_yaw_deg, 0.0)
	assert_lt(r.target_position(0).z, r.target_position(1).z)
	assert_almost_eq(r.target_position(1).x, 0.0, 0.0001)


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
	assert_eq(p.summary_text(), "No description yet")
	assert_eq(p.stats_text(), "Never played")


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
