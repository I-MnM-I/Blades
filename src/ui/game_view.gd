class_name GameView
extends Control
## The inside of a game blade: the 3D case row on the left, the details panel on the right.
## One GameView is shared and moved into whichever game blade is open.

const DETAILS_WIDTH := 0.38  # share of the width used by the details panel

var row := CaseRow.new()
var details := DetailsPanel.new()

var _container := SubViewportContainer.new()
var _viewport := SubViewport.new()
var _camera := Camera3D.new()
var _empty := Label.new()
var _fade := TextureRect.new()
## Where the selected case sits, as a share of the width from the left.
const CASE_FOCUS_X := 0.32


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS

	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_container.gui_input.connect(_on_cases_input)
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
	_camera.position = Vector3(0, 0.0, 1.0)
	_camera.fov = 32
	_viewport.add_child(_camera)
	_viewport.add_child(row)

	# Fade behind the details so cases on the right slide under the text.
	var fade_grad := Gradient.new()
	fade_grad.set_color(0, Color(0, 0, 0, 0))
	fade_grad.set_color(1, Color(0, 0, 0, 0.6))
	fade_grad.add_point(0.35, Color(0, 0, 0, 0.45))
	var fade_tex := GradientTexture2D.new()
	fade_tex.gradient = fade_grad
	fade_tex.fill_to = Vector2(1, 0)
	_fade.texture = fade_tex
	_fade.stretch_mode = TextureRect.STRETCH_SCALE
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)

	_empty.text = "No games here"
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	_empty.visible = false
	add_child(_empty)

	add_child(details)
	row.selection_changed.connect(_show_details)
	resized.connect(_relayout)
	_relayout()


func show_games(games: Array[Game]) -> void:
	row.show_games(games)
	_empty.visible = games.is_empty()
	_show_details(row.selected_game())


func refresh_details() -> void:
	_show_details(row.selected_game())


## A cover or description arrived for game `id`.
func on_meta_ready(id: String) -> void:
	for c in row.cases():
		if c.game.id == id:
			var tex := Fetcher.load_cover(id)
			if tex:
				c.set_cover(tex)
	var g := row.selected_game()
	if g and g.id == id:
		refresh_details()


func _show_details(game: Game) -> void:
	details.show_game(game, Fetcher.load_meta(game.id) if game else {})


func _relayout() -> void:
	var dw := size.x * DETAILS_WIDTH
	_container.position = Vector2.ZERO
	_container.size = size
	_fade.position = Vector2(size.x - dw - 120, 0)
	_fade.size = Vector2(dw + 120, size.y)
	_empty.position = Vector2.ZERO
	_empty.size = Vector2(size.x - dw, size.y)
	# Shift the camera sideways so the selected case sits at CASE_FOCUS_X of the width.
	if size.y > 0:
		var dist := _camera.position.z - CaseRow.BACK
		var half_w := tan(deg_to_rad(_camera.fov / 2.0)) * dist * (size.x / size.y)
		_camera.h_offset = half_w * 2.0 * (0.5 - CASE_FOCUS_X)
	details.position = Vector2(size.x - dw + 12, size.y * 0.14)
	var dsize := Vector2(dw - 44, size.y * 0.74)
	details.size = dsize
	# Wrapped labels measure themselves at the old width first; apply again once they've re-wrapped.
	_fix_details_size.call_deferred(dsize)


func _fix_details_size(dsize: Vector2) -> void:
	details.size = dsize


## Mouse: wheel moves, click selects, double-click plays.
func _on_cases_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				row.select(row.selected_index - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				row.select(row.selected_index + 1)
			MOUSE_BUTTON_LEFT:
				var i := _case_under(event.position)
				if i == -1:
					return
				if event.double_click and i == row.selected_index:
					row.activate()
				else:
					row.select(i)
		_container.accept_event()


func _case_under(pos: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in row.case_count():
		var c := row.case_at(i)
		var p := _camera.unproject_position(c.global_position)
		var half := _camera.unproject_position(c.global_position + Vector3(0.07 * c.scale.x, 0, 0)).x - p.x
		var d := pos.distance_to(p)
		if absf(pos.x - p.x) <= half and d < best_d:
			best = i
			best_d = d
	return best
