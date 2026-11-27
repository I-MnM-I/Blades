class_name Main
extends Control
## The dashboard: loads settings and the library, builds one blade per platform, and moves
## between blades. Later tasks add the case row, details, menus and the System blade.

const SWING_TIME := 0.35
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
var current_blade := 0

var _blades: Array[Blade] = []
var _blade_layer := Control.new()
var _tween: Tween


static func window_mode_for(args: PackedStringArray, config_fullscreen: bool) -> int:
	if "--fullscreen" in args or config_fullscreen:
		return Window.MODE_FULLSCREEN
	return Window.MODE_WINDOWED


func _ready() -> void:
	InputSetup.ensure_actions()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#0e1117")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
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

	if DisplayServer.get_name() != "headless":
		get_window().mode = window_mode_for(OS.get_cmdline_user_args(), config.fullscreen)
	resized.connect(func(): _layout(false))
	rebuild_blades()
	for g in library.games.values():
		fetcher.enqueue(g)
	fetcher.run()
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


func rebuild_blades() -> void:
	var keep := _blades[current_blade].title if current_blade < _blades.size() else ""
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


## Fills a blade's content. Extended by later tasks (case row, System).
func _fill_blade(_b: Blade) -> void:
	pass


func go_to_blade(index: int, animate := true) -> void:
	var i := clampi(index, 0, maxi(0, _blades.size() - 1))
	if i == current_blade and animate:
		return
	current_blade = i
	if animate:
		sounds.play("swing")
	_layout(animate)


func _layout(animate: bool) -> void:
	var n := _blades.size()
	if n == 0:
		return
	var w := size.x
	var h := size.y
	var t := Blade.TAB_WIDTH
	var open_w := maxf(t, w - (n - 1) * t)
	if _tween:
		_tween.kill()
	if animate:
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in n:
		var b := _blades[i]
		var x := i * t if i <= current_blade else w - (n - i) * t
		var bw := open_w if i == current_blade else t
		b.open = i == current_blade
		b.z_index = 0 if i != current_blade else 1
		if animate:
			_tween.tween_property(b, "position", Vector2(x, 0), SWING_TIME)
			_tween.tween_property(b, "size", Vector2(bw, h), SWING_TIME)
			if i == current_blade:
				b.modulate.a = 0.4
				_tween.tween_property(b, "modulate:a", 1.0, SWING_TIME)
		else:
			b.position = Vector2(x, 0)
			b.size = Vector2(bw, h)
			b.modulate.a = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("blade_next"):
		go_to_blade(current_blade + 1)
	elif event.is_action_pressed("blade_prev"):
		go_to_blade(current_blade - 1)
	elif event.is_action_pressed("toggle_fullscreen"):
		var win := get_window()
		win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	else:
		return
	get_viewport().set_input_as_handled()
