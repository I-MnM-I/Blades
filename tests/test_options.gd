extends GutTest


func _game(missing := false) -> Game:
	var g := Game.new()
	g.id = "g"
	g.title = "Scanned Title"
	g.platform = Game.PLATFORM_PC
	g.missing = missing
	g.launch = {"cmd": "/x/play.sh", "args": PackedStringArray(), "cwd": "/x"}
	return g


func test_items_for_normal_game() -> void:
	assert_eq(Array(OptionsMenu.items_for(_game())), ["Fix match", "Edit details", "Hide"])


func test_items_for_hidden_missing_game() -> void:
	var g := _game(true)
	g.hidden = true
	assert_eq(Array(OptionsMenu.items_for(g)), ["Fix match", "Edit details", "Unhide", "Remove"])


func test_remove_only_for_missing() -> void:
	assert_false("Remove" in OptionsMenu.items_for(_game()))
	assert_true("Remove" in OptionsMenu.items_for(_game(true)))


func test_edit_writes_only_changed_overrides() -> void:
	var g := _game()
	OptionsMenu.apply_edit(g, "Scanned Title", Game.PLATFORM_RETRO, "")
	assert_eq_deep(g.overrides, {"platform": Game.PLATFORM_RETRO})
	OptionsMenu.apply_edit(g, "New Name", Game.PLATFORM_RETRO, "")
	assert_eq_deep(g.overrides, {"platform": Game.PLATFORM_RETRO, "title": "New Name"})


func test_edit_back_to_scanned_value_removes_override() -> void:
	var g := _game()
	OptionsMenu.apply_edit(g, "New Name", Game.PLATFORM_PC, "")
	OptionsMenu.apply_edit(g, "Scanned Title", Game.PLATFORM_PC, "")
	assert_false(g.overrides.has("title"))


func test_empty_launch_clears_override() -> void:
	var g := _game()
	OptionsMenu.apply_edit(g, "Scanned Title", Game.PLATFORM_PC, "./other.sh")
	assert_eq(g.overrides["launch"], "./other.sh")
	OptionsMenu.apply_edit(g, "Scanned Title", Game.PLATFORM_PC, "  ")
	assert_false(g.overrides.has("launch"))


func test_edit_keeps_unrelated_overrides() -> void:
	var g := _game()
	g.overrides = {"manual": true, "emulator": "switch_alt"}
	OptionsMenu.apply_edit(g, "X", Game.PLATFORM_PC, "")
	assert_true(g.overrides["manual"])
	assert_eq(g.overrides["emulator"], "switch_alt")


func test_hide_hides_from_blade() -> void:
	var lib := Library.new()
	var g := _game()
	lib.games[g.id] = g
	OptionsMenu.toggle_hidden(g)
	assert_eq(lib.by_platform(Game.PLATFORM_PC, false).size(), 0)
	OptionsMenu.toggle_hidden(g)
	assert_eq(lib.by_platform(Game.PLATFORM_PC, false).size(), 1)


func test_error_card_shows_tail() -> void:
	var card := ErrorCard.new()
	add_child_autofree(card)
	card.show_error("Couldn't start GTA V", "GTA V closed with an error (code 1).", "line a\nline b")
	assert_eq(card.title_text(), "Couldn't start GTA V")
	assert_eq(card.message_text(), "GTA V closed with an error (code 1).")
	assert_eq(card.log_text(), "line a\nline b")
	assert_true(card.log_visible())
	assert_true(card.visible)


func test_error_card_without_tail_hides_log() -> void:
	var card := ErrorCard.new()
	add_child_autofree(card)
	card.show_error("T", "M", "")
	assert_false(card.log_visible())


func test_modal_closes_on_cancel() -> void:
	var card := ErrorCard.new()
	add_child_autofree(card)
	card.show_error("T", "M", "")
	watch_signals(card)
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	card._input(ev)
	assert_false(card.visible)
	assert_signal_emitted(card, "closed")


func test_fix_match_rows() -> void:
	var rows := FixMatch.rows_from(JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/igdb/search_lego_batman2.json")))
	assert_eq(rows.size(), 2)
	assert_eq(rows[1]["label"], "LEGO Batman 2: DC Super Heroes (2012)")
	assert_eq(rows[1]["igdb_id"], 900)
	assert_eq(rows[0]["label"], "LEGO Batman 2: DC Super Heroes - Collector Pack")


func test_dialogs_use_the_blades_theme() -> void:
	var m := Modal.new()
	add_child_autofree(m)
	assert_true(m.theme != null and m.theme.has_stylebox("normal", "Button"))
