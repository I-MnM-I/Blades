class_name GameView
extends Control
## The inside of a game blade: the game list on the left, and a glass preview panel on the right
## with the selected game's 3D case and its details. One GameView is shared and moved into
## whichever game blade is open.

const LIST_SHARE := 0.34   # share of the width used by the list
const GAP := 18.0
const CASE_SHARE := 0.5   # share of the preview panel used by the case
const TURN_IN_YAW := -40.0 # a new case turns in from this angle...
const REST_YAW := -16.0    # ...and settles at this one, so it reads as a box

var list := GameList.new()
var details := DetailsPanel.new()

var _preview := Panel.new()
var _container := SubViewportContainer.new()
var _viewport := SubViewport.new()
var _camera := Camera3D.new()
var _case: GameCase


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(list)

	var glass := StyleBoxFlat.new()
	glass.bg_color = Color(0, 0, 0, 0.16)
	glass.border_color = Color(1, 1, 1, 0.14)
	glass.set_border_width_all(1)
	glass.set_corner_radius_all(14)
	_preview.add_theme_stylebox_override("panel", glass)
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_preview)

	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_container.gui_input.connect(_on_case_input)
	add_child(_container)
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_container.add_child(_viewport)

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_viewport.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, -35, 0)
	key.light_energy = 1.1
	_viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, 150, 0)
	rim.light_energy = 0.5
	_viewport.add_child(rim)
	_camera.fov = 32
	_viewport.add_child(_camera)

	add_child(details)
	list.selection_changed.connect(func(g: Game): _show(g))
	resized.connect(_relayout)
	_relayout()


func show_games(games: Array[Game]) -> void:
	list.show_games(games)
	_show(list.selected_game())


func refresh_details() -> void:
	_show_details(list.selected_game())


## The case on show, or null when the blade is empty.
func shown_case() -> GameCase:
	return _case


## A cover or description arrived for game `id`.
func on_meta_ready(id: String) -> void:
	var g := list.selected_game()
	if g == null or g.id != id:
		return
	var tex := Fetcher.load_cover(id)
	if tex and _case:
		_case.set_cover(tex)
	refresh_details()


func _show(game: Game) -> void:
	_show_details(game)
	if _case and game and _case.game.id == game.id:
		return
	if _case:
		_case.queue_free()
		_case = null
	if game == null:
		return
	_case = GameCase.new()
	_case.rest_yaw_deg = TURN_IN_YAW
	_case.select_yaw_deg = REST_YAW
	_viewport.add_child(_case)
	_case.setup(game)
	_case.selected = true  # turns to face you, grows and sweeps its shine


func _show_details(game: Game) -> void:
	details.show_game(game, Fetcher.load_meta(game.id) if game else {})


func _relayout() -> void:
	var lw := clampf(size.x * LIST_SHARE, 260.0, 460.0)
	list.position = Vector2.ZERO
	list.size = Vector2(lw, size.y)
	var px := lw + GAP
	var pw := maxf(0.0, size.x - px)
	_preview.position = Vector2(px, 0)
	_preview.size = Vector2(pw, size.y)
	var cw := pw * CASE_SHARE
	_container.position = Vector2(px, 0)
	_container.size = Vector2(cw, size.y)
	_frame_case(cw, size.y)
	details.position = Vector2(px + cw + 8, size.y * 0.08)
	var dsize := Vector2(maxf(0.0, pw - cw - 36), size.y * 0.84)
	details.size = dsize
	# Wrapped labels measure themselves at the old width first; apply again once they've re-wrapped.
	_fix_details_size.call_deferred(dsize)


## Moves the camera back far enough that the biggest case fits the case area with a margin.
func _frame_case(w: float, h: float) -> void:
	if w <= 0 or h <= 0:
		return
	var s := GameCase.SELECT_SCALE
	var big := GameCase.case_size("green")
	var t := tan(deg_to_rad(_camera.fov / 2.0))
	var dist_h := (big.y * s * 0.5 * 1.08) / t
	var dist_w := (big.x * s * 0.5 * 1.2) / (t * (w / h))
	_camera.position = Vector3(0, 0, maxf(dist_h, dist_w))


func _fix_details_size(dsize: Vector2) -> void:
	details.size = dsize


## Mouse on the case: double-click plays, the wheel moves through the list.
func _on_case_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			list.select(list.selected_index - 1)
		MOUSE_BUTTON_WHEEL_DOWN:
			list.select(list.selected_index + 1)
		MOUSE_BUTTON_LEFT:
			if event.double_click:
				list.activate()
		_:
			return
	_container.accept_event()
