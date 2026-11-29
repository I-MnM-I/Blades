extends GutTest


func _games(n: int) -> Array[Game]:
	var out: Array[Game] = []
	for i in n:
		var g := Game.new()
		g.id = "g%d" % i
		g.title = "Game %d" % i
		g.platform = Game.PLATFORM_360
		out.append(g)
	return out


## A list tall enough for exactly `rows` rows.
func _list(n: int, rows := 8) -> GameList:
	var l := GameList.new()
	add_child_autofree(l)
	l.size = Vector2(300, GameList.PAD * 2 + rows * GameList.ROW_H)
	l.show_games(_games(n))
	return l


func test_show_games_selects_first() -> void:
	var l := _list(3)
	assert_eq(l.count(), 3)
	assert_eq(l.selected_index, 0)
	assert_eq(l.selected_game().id, "g0")


func test_select_changes_selection_and_emits() -> void:
	var l := _list(3)
	watch_signals(l)
	l.select(1)
	assert_eq(l.selected_index, 1)
	assert_signal_emitted_with_parameters(l, "selection_changed", [l.selected_game()])


func test_select_clamps() -> void:
	var l := _list(3)
	l.select(10)
	assert_eq(l.selected_index, 2)
	l.select(-4)
	assert_eq(l.selected_index, 0)


func test_select_same_index_does_not_emit() -> void:
	var l := _list(3)
	watch_signals(l)
	l.select(0)
	assert_signal_not_emitted(l, "selection_changed")


func test_activate_emits_selected_game() -> void:
	var l := _list(2)
	l.select(1)
	watch_signals(l)
	l.activate()
	assert_signal_emitted_with_parameters(l, "activated", [l.selected_game()])


func test_empty_list() -> void:
	var l := _list(0)
	assert_null(l.selected_game())
	watch_signals(l)
	l.select(1)
	l.activate()
	assert_eq(l.selected_index, 0)
	assert_signal_not_emitted(l, "activated")


func test_show_games_keeps_selection_by_id() -> void:
	var l := _list(4)
	l.select(2)
	l.show_games(_games(4))
	assert_eq(l.selected_index, 2)


func test_scrolls_to_keep_selection_visible() -> void:
	var l := _list(20, 5)
	assert_eq(l.visible_rows(), 5)
	l.select(12)
	assert_true(12 >= l.top_row and 12 < l.top_row + 5, "row 12 visible, top %d" % l.top_row)
	l.select(0)
	assert_eq(l.top_row, 0)


func test_never_scrolls_past_the_end() -> void:
	var l := _list(6, 5)
	l.select(5)
	assert_eq(l.top_row, 1)


func test_row_at_maps_positions_to_rows() -> void:
	var l := _list(20, 5)
	l.select(12)
	var top := l.top_row
	assert_eq(l.row_at(Vector2(50, GameList.PAD + 2)), top)
	assert_eq(l.row_at(Vector2(50, GameList.PAD + GameList.ROW_H * 2 + 2)), top + 2)
	assert_eq(l.row_at(Vector2(50, -5)), -1)
	assert_eq(_list(2).row_at(Vector2(50, GameList.PAD + GameList.ROW_H * 5)), -1)


func test_click_selects_and_double_click_plays() -> void:
	var l := _list(4)
	watch_signals(l)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(50, GameList.PAD + GameList.ROW_H * 2 + 4)
	l._gui_input(click)
	assert_eq(l.selected_index, 2)
	assert_signal_not_emitted(l, "activated")
	click.double_click = true
	l._gui_input(click)
	assert_signal_emitted_with_parameters(l, "activated", [l.selected_game()])


func test_rows_sit_inside_the_frame_with_room_for_an_icon() -> void:
	assert_gt(GameList.INSET, 0.0)
	assert_eq(GameList.TEXT_X, GameList.INSET + GameList.BAR_PAD + GameList.ICON_W + GameList.ICON_GAP)


func test_icon_is_null_without_a_cover() -> void:
	var l := _list(2)
	assert_null(l.icon_for(0), "no cover downloaded: a mini case is drawn instead")


func test_second_line_shows_developer_and_year() -> void:
	var base := FakeTree.temp_base("list_meta")
	FakeTree.remove(base)
	DirAccess.make_dir_recursive_absolute(base)
	Paths.override_dir = base
	DirAccess.make_dir_recursive_absolute(Paths.cache_dir("g1"))
	AtomicFile.save_json(Paths.cache_dir("g1") + "/meta.json", {"developer": "Some Studio", "first_release_year": 2005})
	var l := _list(3)
	assert_eq(l.subtitle_for(1), "Some Studio · 2005")
	assert_eq(l.subtitle_for(0), "", "nothing known: no second line")
	FakeTree.remove(base)
	Paths.override_dir = ""
