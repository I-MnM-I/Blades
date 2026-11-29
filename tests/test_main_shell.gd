extends GutTest
## Dashboard shell tests. Each test gets its own data dir with an empty-roots config, so the real
## game folders are never scanned.

var base := ""


func before_each() -> void:
	base = FakeTree.temp_base("main")
	FakeTree.remove(base)
	DirAccess.make_dir_recursive_absolute(base)
	Paths.override_dir = base
	var c := Config.new()
	c.game_roots = PackedStringArray()
	c.rom_roots = PackedStringArray()
	c.save_to(Paths.config_path())


func after_each() -> void:
	FakeTree.remove(base)
	Paths.override_dir = ""


func _game(id: String, platform: String, played := 0, hidden := false) -> Game:
	var g := Game.new()
	g.id = id
	g.title = id
	g.platform = platform
	g.source_path = "/nonexistent/" + id
	g.overrides["manual"] = true  # keeps it in the library without a real folder
	g.last_played = played
	g.hidden = hidden
	return g


func _main_with(games: Array) -> Main:
	var lib := Library.new()
	for g in games:
		lib.games[g.id] = g
	lib.save_to(Paths.library_path())
	var m: Main = load("res://src/ui/main.tscn").instantiate()
	add_child_autofree(m)
	return m


func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await wait_physics_frames(2)


func test_blades_hide_empty_platforms() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("b", Game.PLATFORM_SWITCH)])
	assert_eq(Array(m.blade_names()), [Game.PLATFORM_360, Game.PLATFORM_SWITCH, "System"])


func test_hidden_only_platform_is_hidden() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("b", Game.PLATFORM_PS3, 0, true)])
	assert_eq(Array(m.blade_names()), [Game.PLATFORM_360, "System"])


func test_recent_only_when_played() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360, 1000)])
	assert_eq(Array(m.blade_names()), ["Recent", Game.PLATFORM_360, "System"])


func test_empty_library_still_has_system() -> void:
	var m := _main_with([])
	assert_eq(Array(m.blade_names()), ["System"])


func test_blade_next_prev_clamps() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("b", Game.PLATFORM_PS3)])
	assert_eq(m.current_blade, 0)
	await _press("blade_next")
	assert_eq(m.current_blade, 1)
	await _press("blade_next")
	await _press("blade_next")
	assert_eq(m.current_blade, 2)
	await _press("blade_prev")
	assert_eq(m.current_blade, 1)
	m.go_to_blade(-5)
	assert_eq(m.current_blade, 0)


func test_blades_laid_out_with_current_widest() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("b", Game.PLATFORM_PS3)])
	m.go_to_blade(1, false)
	var blades := m.blades()
	assert_eq(blades.size(), 3)
	assert_gt(blades[1].size.x, blades[0].size.x)
	assert_lt(blades[0].position.x, blades[1].position.x)
	assert_lt(blades[1].position.x, blades[2].position.x)


func test_input_actions_registered() -> void:
	_main_with([])
	for a in ["blade_prev", "blade_next", "move_left", "move_right", "move_up", "move_down", "play", "back", "options", "scroll_up", "scroll_down", "toggle_fullscreen"]:
		assert_true(InputMap.has_action(a), a)


func test_fullscreen_flag() -> void:
	assert_eq(Main.window_mode_for(PackedStringArray(["--fullscreen"]), false), Window.MODE_FULLSCREEN)
	assert_eq(Main.window_mode_for(PackedStringArray(), true), Window.MODE_FULLSCREEN)
	assert_eq(Main.window_mode_for(PackedStringArray(), false), Window.MODE_WINDOWED)


func test_open_blade_shows_its_games_in_view() -> void:
	var m := _main_with([_game("x1", Game.PLATFORM_360), _game("x2", Game.PLATFORM_360), _game("p1", Game.PLATFORM_PS3)])
	m.go_to_blade(0, false)
	assert_eq(m.view.list.count(), 2)
	assert_eq(m.view.get_parent(), m.blades()[0].content)
	m.go_to_blade(1, false)
	assert_eq(m.view.list.count(), 1)
	assert_eq(m.view.details.title_text(), "p1")


func test_recent_blade_lists_recent_games() -> void:
	var m := _main_with([_game("old", Game.PLATFORM_360, 100), _game("new", Game.PLATFORM_PS3, 200)])
	m.go_to_blade(0, false)
	assert_eq(m.view.list.selected_game().id, "new")


func test_move_actions_change_selection() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("b", Game.PLATFORM_360)])
	await _press("move_down")
	assert_eq(m.view.list.selected_index, 1)
	assert_eq(m.view.details.title_text(), "b")
	assert_eq(m.view.shown_case().game.id, "b")
	await _press("move_up")
	assert_eq(m.view.list.selected_index, 0)
	assert_eq(m.current_blade, 0)


func test_view_hidden_on_system_blade() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360)])
	m.go_to_blade(1, false)
	assert_false(m.view.visible)


func test_options_opens_and_blocks_dashboard_input() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("b", Game.PLATFORM_360)])
	await _press("options")
	assert_true(m.options.visible)
	await _press("move_down")
	assert_eq(m.view.list.selected_index, 0)
	await _press("back")
	assert_false(m.options.visible)


func test_hide_from_options_updates_blades_and_saves() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("p", Game.PLATFORM_PS3)])
	m.options.open_for(m.library.games["p"])
	m.options._on_item("Hide")
	assert_eq(Array(m.blade_names()), [Game.PLATFORM_360, "System"])
	assert_true(Library.load_from(Paths.library_path()).games["p"].hidden)


func test_error_card_shown_for_launch_error() -> void:
	var g := _game("bad", Game.PLATFORM_RETRO)
	g.system = "ps2"
	var m := _main_with([g])
	m.launch(m.library.games["bad"])
	assert_true(m.error_card.visible)
	assert_string_contains(m.error_card.message_text(), "File not found")


func test_recovered_library_shows_notice() -> void:
	var lib := Library.new()
	lib.games["a"] = _game("a", Game.PLATFORM_360)
	lib.save_to(Paths.library_path())
	lib.save_to(Paths.library_path())
	var f := FileAccess.open(Paths.library_path(), FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	var m: Main = load("res://src/ui/main.tscn").instantiate()
	add_child_autofree(m)
	assert_true(m.error_card.visible)
	assert_eq(m.error_card.message_text(), "Your library was restored from a backup.")


func test_system_blade_has_settings_and_rescan_works() -> void:
	var m := _main_with([])
	var sys: SystemBlade = m.blades()[0].content.get_child(0)
	assert_true(sys is SystemBlade)
	FakeTree.make(base, {"games/Stardew/play.sh": ""})
	sys.add_root("games", base + "/games")
	sys.rescan()
	assert_eq(sys.status_text(), "Found 1 game")
	await wait_physics_frames(2)
	assert_eq(Array(m.blade_names()), [Game.PLATFORM_PC, "System"])


func _stick(value: float, axis := JOY_AXIS_LEFT_Y) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await wait_physics_frames(1)


func test_stick_push_moves_once_per_push() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("b", Game.PLATFORM_360), _game("c", Game.PLATFORM_360), _game("d", Game.PLATFORM_360)])
	for v in [0.6, 0.8, 0.9, 1.0, 0.95]:
		await _stick(v)
	assert_eq(m.view.list.selected_index, 1)
	await _stick(0.0)
	await _stick(0.9)
	assert_eq(m.view.list.selected_index, 2)


func test_input_ignored_while_game_runs() -> void:
	var g := _game("run", Game.PLATFORM_360)
	g.overrides["launch"] = "sleep 0.5"
	var m := _main_with([g, _game("p", Game.PLATFORM_PS3)])
	m.runner.sandboxed = false
	m.launch(m.library.games["run"])
	assert_true(m.runner.is_running())
	await _press("blade_next")
	await _press("options")
	assert_eq(m.current_blade, 0)
	assert_false(m.options.visible)
	await wait_for_signal(m.runner.game_finished, 5)


func test_input_ignored_when_window_unfocused() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("p", Game.PLATFORM_PS3)])
	m.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _press("blade_next")
	assert_eq(m.current_blade, 0)
	m.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _press("blade_next")
	assert_eq(m.current_blade, 1)


func test_left_right_switch_blades() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("b", Game.PLATFORM_360), _game("p", Game.PLATFORM_PS3)])
	await _press("move_right")
	assert_eq(m.current_blade, 1)
	assert_eq(m.view.list.count(), 1)
	await _press("move_left")
	assert_eq(m.current_blade, 0)


func test_stick_sideways_switches_blade_once_per_push() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("p", Game.PLATFORM_PS3)])
	for v in [0.6, 0.9, 1.0]:
		await _stick(v, JOY_AXIS_LEFT_X)
	assert_eq(m.current_blade, 1)
	await _stick(0.0, JOY_AXIS_LEFT_X)
	await _stick(-0.9, JOY_AXIS_LEFT_X)
	assert_eq(m.current_blade, 0)


func test_open_blade_header_and_hints() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("b", Game.PLATFORM_360)])
	var b := m.blades()[0]
	assert_eq(b.heading_text(), "Xbox 360")
	assert_eq(b.subheading_text(), "2 games")
	assert_string_contains(b.hints_text(), "play")
	assert_string_contains(m.blades()[1].hints_text(), "select")


func test_blades_overlap_like_a_deck() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("p", Game.PLATFORM_PS3)])
	var bl := m.blades()
	m.go_to_blade(0, false)
	assert_gt(bl[0].position.x + bl[0].size.x, bl[1].position.x)
	assert_lt(bl[0].z_index, bl[1].z_index)


func test_only_the_open_blade_is_coloured() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("p", Game.PLATFORM_PS3)])
	var bl := m.blades()
	m.go_to_blade(0, false)
	assert_eq(bl[0].colour_amount(), 1.0, "open blade in colour")
	assert_eq(bl[1].colour_amount(), 0.0, "closed blade is silver")
	m.go_to_blade(1, false)
	assert_eq(bl[0].colour_amount(), 0.0)
	assert_eq(bl[1].colour_amount(), 1.0)


func test_tray_shows_play_and_follows_selection() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("b", Game.PLATFORM_360)])
	var b := m.blades()[0]
	m.go_to_blade(0, false)
	assert_eq(b.status_text(), "Play: a")
	m.view.list.select(1)
	assert_eq(b.status_text(), "Play: b")


func test_system_tray_has_no_play_line() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360)])
	var sys := m.blades()[m.blades().size() - 1]
	assert_eq(sys.title, "System")
	assert_eq(sys.status_text(), "")


func test_tabs_darken_toward_the_screen_edge() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("p", Game.PLATFORM_PS3)])
	var bl := m.blades()
	m.go_to_blade(0, false)
	assert_eq(bl[0].depth, 0.0, "open blade is not shaded")
	assert_gt(bl[1].depth, 0.0)
	assert_gt(bl[2].depth, bl[1].depth, "further from the open blade is darker")


func test_list_icons_use_the_blade_colour() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("p", Game.PLATFORM_PS3)])
	m.go_to_blade(1, false)
	assert_eq(m.view.list.tint, m.blades()[1].color)


func test_opening_blade_swings_in_on_its_hinge() -> void:
	var m := _main_with([_game("a", Game.PLATFORM_360), _game("p", Game.PLATFORM_PS3)])
	var bl := m.blades()
	m.go_to_blade(0, false)
	assert_eq(bl[1].swing, 0.0)
	m.go_to_blade(1)
	assert_gt(bl[1].swing, 30.0, "starts turned away")
	assert_eq(bl[1].scale.x, 1.0, "no squash: the swing is real perspective")
	await wait_seconds(Main.SWING_TIME + 0.15)
	assert_almost_eq(bl[1].swing, 0.0, 0.01, "ends flat")

