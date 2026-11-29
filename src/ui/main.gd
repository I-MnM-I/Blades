class_name Main
extends Control
## The dashboard: loads settings and the library, builds one blade per platform, and moves
## between blades over a glowing backdrop.

const SWING_TIME := 0.35
const SWING_FROM := 70.0  # degrees a blade is turned away when it starts to open
const MARGIN_Y := 24.0   # backdrop visible above and below the blades
const TUCK := 18.0       # each blade slides this far under the next, like a fanned deck
const GAME_HINTS := [["A", "play"], ["X", "options"], ["LB RB", "blades"]]
const SYSTEM_HINTS := [["A", "select"], ["LB RB", "blades"]]
const BLADE_COLORS := {
	"Recent": Color("#d8d8d8"),
	Game.PLATFORM_360: Color("#7cc242"),
	Game.PLATFORM_PS3: Color("#3a6fd8"),
	Game.PLATFORM_SWITCH: Color("#e4473c"),
	Game.PLATFORM_PC: Color("#9b59d0"),
	Game.PLATFORM_RETRO: Color("#f0a03a"),
	Game.PLATFORM_UNKNOWN: Color("#8a8f98"),
	"System": Color("#5c6773"),
}

var config: Config
var library: Library
var runner: Runner
var client: IgdbClient
var fetcher: Fetcher
var sounds: UiSounds
var view: GameView
var options: OptionsMenu
var fix_match: FixMatch
var error_card: ErrorCard
var backdrop := Backdrop.new()
var current_blade := 0

var _blades: Array[Blade] = []
var _blade_layer := Control.new()
var _tween: Tween
var _focused := true
## Last direction of each stick axis, so one push moves once.
var _stick_dir := {}


static func window_mode_for(args: PackedStringArray, config_fullscreen: bool) -> int:
	if "--fullscreen" in args or config_fullscreen:
		return Window.MODE_FULLSCREEN
	return Window.MODE_WINDOWED


func _ready() -> void:
	InputSetup.ensure_actions()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	_blade_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blade_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_blade_layer)

	config = Config.load_from(Paths.config_path())
	library = Library.load_from(Paths.library_path())
	library.rescan(config)
	library.save_to(Paths.library_path())

	sounds = UiSounds.new()
	add_child(sounds)
	sounds.set_volume(config.volume)
	runner = Runner.new()
	add_child(runner)
	client = IgdbClient.new()
	client.config = config
	add_child(client)
	fetcher = Fetcher.new()
	fetcher.client = client
	fetcher.config = config
	add_child(fetcher)
	fetcher.meta_ready.connect(func(id): view.on_meta_ready(id))
	runner.game_started.connect(_on_game_started)
	runner.game_finished.connect(func(g, _s): _on_game_ended(g))
	runner.game_failed.connect(_on_game_failed)

	view = GameView.new()
	view.list.activated.connect(launch)
	view.list.selection_changed.connect(func(_g): _update_status())
	add_child(view)

	options = OptionsMenu.new()
	fix_match = FixMatch.new()
	fix_match.client = client
	error_card = ErrorCard.new()
	for modal in [options, fix_match, error_card]:
		add_child(modal)
	options.changed.connect(_on_game_changed)
	options.removed.connect(func(g: Game):
		library.remove(g.id)
		_on_game_changed(g))
	options.fix_match_requested.connect(func(g: Game): fix_match.open_for(g))
	fix_match.picked.connect(func(g: Game, igdb_id: int):
		fetcher.refetch(g, igdb_id)
		library.save_to(Paths.library_path())
		fetcher.run())

	if DisplayServer.get_name() != "headless":
		get_window().mode = window_mode_for(OS.get_cmdline_user_args(), config.fullscreen)
	resized.connect(func(): _layout(false))
	rebuild_blades()
	for g in library.games.values():
		fetcher.enqueue(g)
	fetcher.run()
	if library.recovered:
		show_error("Library restored", "Your library was restored from a backup.", "")
	_maybe_screenshot()


## `--screenshot=<file.png>` saves the window after it settles and quits (README images, checks).
## `--blade=<n>` opens blade n first.
func _maybe_screenshot() -> void:
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			shot = Paths.expand(arg.get_slice("=", 1))
		elif arg.begins_with("--blade="):
			go_to_blade(arg.get_slice("=", 1).to_int(), false)
	if shot == "":
		return
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot)
	get_tree().quit()


func blade_names() -> PackedStringArray:
	var names := PackedStringArray()
	if not library.recent(1).is_empty():
		names.append("Recent")
	names.append_array(library.platforms_present(config.show_hidden))
	names.append("System")
	return names


func blades() -> Array[Blade]:
	return _blades


func games_for_blade(title: String) -> Array[Game]:
	if title == "Recent":
		return library.recent()
	if title == "System":
		return [] as Array[Game]
	return library.by_platform(title, config.show_hidden)


func current_title() -> String:
	return _blades[current_blade].title if current_blade < _blades.size() else ""


func rebuild_blades() -> void:
	var keep := current_title()
	if view and view.get_parent() != self:
		view.reparent(self, false)
	for b in _blades:
		b.queue_free()
	_blades.clear()
	for name in blade_names():
		var b := Blade.new(name, BLADE_COLORS.get(name, Color.GRAY))
		b.tab_pressed.connect(func(bl: Blade): go_to_blade(_blades.find(bl)))
		_blade_layer.add_child(b)
		_blades.append(b)
		_fill_blade(b)
	var idx := 0
	for i in _blades.size():
		if _blades[i].title == keep:
			idx = i
	current_blade = idx
	_layout(false)
	_show_current()
	backdrop.set_tint(_blades[idx].color if not _blades.is_empty() else Color.GRAY, false)


## Puts the shared game view into the open blade and fills it.
func _show_current() -> void:
	if view == null or _blades.is_empty():
		return
	var b := _blades[current_blade]
	if b.title == "System":
		b.set_status("")
		view.visible = false
		var sys := b.content.get_child(0) as SystemBlade
		if sys and is_inside_tree():
			sys.focus_first.call_deferred()
		return
	if view.get_parent() != b.content:
		view.reparent(b.content, false)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.visible = true
	view.list.tint = b.color
	view.show_games(games_for_blade(b.title))
	_update_status()


## The open blade's tray says what A will do.
func _update_status() -> void:
	if _blades.is_empty() or _blades[current_blade].title == "System":
		return
	var g := view.list.selected_game()
	_blades[current_blade].set_status("Play: %s" % g.effective("title") if g else "")


func launch(game: Game) -> void:
	if game == null:
		return
	if runner.is_running():
		show_error("A game is already running", "Close it before starting another one.", "")
		return
	runner.launch(game, config)


func _on_game_started(_game: Game) -> void:
	sounds.play("launch")
	_update_modal_input()
	if config.on_launch == "hide" and DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_MINIMIZED


func _on_game_ended(_game: Game) -> void:
	_update_modal_input()
	_restore_window()
	library.save_to(Paths.library_path())
	if Array(blade_names()) != _blades.map(func(b): return b.title):
		rebuild_blades()
	else:
		view.refresh_details()


func _on_game_failed(game: Game, message: String, log_tail: String) -> void:
	_on_game_ended(game)
	show_error("Couldn't start %s" % str(game.effective("title")), message, log_tail)


func _restore_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var win := get_window()
	if win.mode == Window.MODE_MINIMIZED:
		win.mode = window_mode_for(OS.get_cmdline_user_args(), config.fullscreen)
	win.grab_focus()


func show_error(title: String, message: String, log_tail: String) -> void:
	error_card.show_error(title, message, log_tail)


## A game was edited, hidden or removed: save and redraw.
func _on_game_changed(_game: Game) -> void:
	library.save_to(Paths.library_path())
	rebuild_blades()


func modal_open() -> bool:
	return options.visible or fix_match.visible or error_card.visible


## Game blades share the GameView (moved in by _show_current); System gets its settings page.
func _fill_blade(b: Blade) -> void:
	if b.title != "System":
		var n := games_for_blade(b.title).size()
		b.set_subheading("%d game%s" % [n, "" if n == 1 else "s"])
		b.set_hints(GAME_HINTS)
		return
	b.set_subheading("settings")
	b.set_hints(SYSTEM_HINTS)
	var sys := SystemBlade.new()
	sys.setup(config, rescan)
	sys.settings_changed.connect(_on_settings_changed)
	b.content.add_child(sys)


## Rescans, saves, fetches art for new games and redraws. Returns the number of games.
func rescan() -> int:
	library.rescan(config)
	library.save_to(Paths.library_path())
	for g in library.games.values():
		fetcher.enqueue(g)
	fetcher.run()
	rebuild_blades.call_deferred()
	return library.games.size()


func _on_settings_changed() -> void:
	sounds.set_volume(config.volume)
	fetcher.run()
	if Array(blade_names()) != _blades.map(func(b): return b.title):
		rebuild_blades.call_deferred()


func go_to_blade(index: int, animate := true) -> void:
	var i := clampi(index, 0, maxi(0, _blades.size() - 1))
	if i == current_blade and animate:
		return
	current_blade = i
	if animate:
		sounds.play("swing")
	_layout(animate)
	_show_current()
	backdrop.set_tint(_blades[i].color, animate)


func _layout(animate: bool) -> void:
	var n := _blades.size()
	if n == 0:
		return
	var w := size.x
	var h := maxf(0.0, size.y - MARGIN_Y * 2.0)
	var t := Blade.TAB_WIDTH
	var open_w := maxf(t, w - (n - 1) * t)
	if _tween:
		_tween.kill()
	if animate:
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in n:
		var b := _blades[i]
		var x := i * t if i <= current_blade else w - (n - i) * t
		var last := i == n - 1
		var bw := (open_w if i == current_blade else t) + (0.0 if last else TUCK)
		var opening := i == current_blade and not b.open
		b.open = i == current_blade
		b.tuck = 0.0 if last else TUCK
		b.z_index = i  # each blade lies on the one before it
		b.depth = clampf(absf(i - current_blade) / 4.0, 0.0, 1.0) if i != current_blade else 0.0
		b.pivot_offset = Vector2(0, h / 2.0)
		if animate:
			_tween.tween_property(b, "position", Vector2(x, MARGIN_Y), SWING_TIME)
			_tween.tween_property(b, "size", Vector2(bw, h), SWING_TIME)
			if opening:
				# Swing open on the hinge edge in perspective, like a door turning toward you.
				b.swing = SWING_FROM
				_tween.tween_property(b, "swing", 0.0, SWING_TIME)
		else:
			b.position = Vector2(x, MARGIN_Y)
			b.size = Vector2(bw, h)
			b.swing = 0.0


## While a game runs or Blades isn't focused, controller input belongs to the game: ignore it.
func input_blocked() -> bool:
	return not _focused or (runner != null and runner.is_running())


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
	else:
		return
	_update_modal_input()


func _update_modal_input() -> void:
	for m in [options, fix_match, error_card]:
		if m:
			m.set_process_input(not input_blocked())


func _unhandled_input(event: InputEvent) -> void:
	if input_blocked() or modal_open():
		return
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		_on_stick(event.axis, event.axis_value)
		get_viewport().set_input_as_handled()
		return
	if view.visible and event.is_action_pressed("options"):
		var g := view.list.selected_game()
		if g:
			options.open_for(g)
	elif event.is_action_pressed("blade_next") or event.is_action_pressed("move_right"):
		go_to_blade(current_blade + 1)
	elif event.is_action_pressed("blade_prev") or event.is_action_pressed("move_left"):
		go_to_blade(current_blade - 1)
	elif view.visible and event.is_action_pressed("move_down", true):
		_move(1)
	elif view.visible and event.is_action_pressed("move_up", true):
		_move(-1)
	elif view.visible and event.is_action_pressed("play"):
		view.list.activate()
	elif view.visible and event.is_action_pressed("scroll_down"):
		view.details.scroll(3)
	elif view.visible and event.is_action_pressed("scroll_up"):
		view.details.scroll(-3)
	elif event.is_action_pressed("toggle_fullscreen"):
		var win := get_window()
		win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	else:
		return
	get_viewport().set_input_as_handled()


## Left stick: sideways switches blades, up and down move through the list. One move per push.
func _on_stick(axis: int, value: float) -> void:
	var dir := 0
	if value > 0.5:
		dir = 1
	elif value < -0.5:
		dir = -1
	if dir != 0 and dir != _stick_dir.get(axis, 0):
		if axis == JOY_AXIS_LEFT_X:
			go_to_blade(current_blade + dir)
		elif view.visible:
			_move(dir)
	_stick_dir[axis] = dir


func _move(step: int) -> void:
	var before := view.list.selected_index
	view.list.select(before + step)
	if view.list.selected_index != before:
		sounds.play("move")
