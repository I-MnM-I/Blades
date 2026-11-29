class_name Blade
extends Control
## One blade. Closed, it is a chrome tab with its name written down the edge. Open, it turns its
## own colour and shows its name, game count and clock, its content, a tray saying what A will
## do, and button hints in the bottom corners.

signal tab_pressed(blade: Blade)

const TAB_WIDTH := 46.0
const STRIP_H := 62.0   # title area (below the top bezel)
const HEADER_H := 72.0  # title area plus the gap under it
const FOOTER_H := 96.0  # tray, hints and the bottom bezel
const TRAY_H := 34.0
const HINT_H := 26.0
const PAD_X := 24.0
const SHADER := preload("res://assets/shaders/blade.gdshader")
const SWING_SHADER := preload("res://assets/shaders/swing.gdshader")
const FOCAL := 1400.0  # perspective camera distance for the swing, in pixels
const TAB_INK := Color("#3b4048")  # label colour on a silver tab

var title := ""
var color := Color.GRAY
var open := false:
	set = set_open
## How many pixels of this blade sit under the next one (the fanned-deck overlap).
var tuck := 0.0:
	set(v):
		tuck = v
		if is_inside_tree():
			_relayout()
## How far this tab sits from the open blade, 0..1: further tabs are shaded darker.
var depth := 0.0:
	set(v):
		depth = clampf(v, 0.0, 1.0)
		_mat.set_shader_parameter("depth", depth)
## How far the blade is turned away on its hinge, in degrees (0 = flat). Animated when a blade
## opens.
var swing := 0.0:
	set(v):
		swing = maxf(0.0, v)
		_swing_mat.set_shader_parameter("angle", swing)
		_update_swing_rect()
## Blade-specific UI goes in here.
var content := Control.new()

# Everything is drawn inside this group so the swing shader can turn it as one flat panel.
var _group := CanvasGroup.new()
var _swing_mat := ShaderMaterial.new()
var _glass := ColorRect.new()
var _mat := ShaderMaterial.new()
var _shadow := TextureRect.new()
var _label := Label.new()
var _heading := Label.new()
var _subheading := Label.new()
var _clock := Label.new()
var _tray := PanelContainer.new()
var _status := Label.new()
var _play := PlayIcon.new()
var _left_hints := HBoxContainer.new()
var _right_hints := HBoxContainer.new()
var _hints: Array = []


func _init(blade_title := "", blade_color := Color.GRAY) -> void:
	title = blade_title
	color = blade_color
	mouse_filter = Control.MOUSE_FILTER_STOP
	_mat.shader = SHADER
	_mat.set_shader_parameter("tint", color)
	_mat.set_shader_parameter("tab_w", TAB_WIDTH)
	_mat.set_shader_parameter("colour", 0.0)
	_swing_mat.shader = SWING_SHADER
	_swing_mat.set_shader_parameter("focal", FOCAL)
	_group.material = _swing_mat


## Where point `p` of a flat blade of `size` appears once swung `angle_deg` away on its left
## hinge. Same maths as swing.gdshader (which applies the inverse).
static func swing_point(p: Vector2, angle_deg: float, size: Vector2) -> Vector2:
	var a := deg_to_rad(angle_deg)
	var k := FOCAL / (FOCAL + p.x * sin(a))
	var cy := size.y / 2.0
	return Vector2(p.x * cos(a) * k, cy + (p.y - cy) * k)


## The inverse of swing_point: which point of the flat blade shows at screen point `q`.
static func unswing_point(q: Vector2, angle_deg: float, size: Vector2) -> Vector2:
	var a := deg_to_rad(angle_deg)
	var x := q.x * FOCAL / (FOCAL * cos(a) - q.x * sin(a))
	var cy := size.y / 2.0
	return Vector2(x, cy + (q.y - cy) * (FOCAL + x * sin(a)) / FOCAL)


func swing_material() -> ShaderMaterial:
	return _swing_mat


func _ready() -> void:
	add_child(_group)
	# Soft shadow cast to the left onto the blade underneath.
	var sg := Gradient.new()
	sg.set_color(0, Color(0, 0, 0, 0))
	sg.set_color(1, Color(0, 0, 0, 0.35))
	var st := GradientTexture2D.new()
	st.gradient = sg
	st.fill_to = Vector2(1, 0)
	_shadow.texture = st
	_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_group.add_child(_shadow)

	_glass.material = _mat
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_group.add_child(_glass)

	_label.text = title.to_lower()
	_style_label(_label, 20, 500)
	_label.rotation_degrees = 90
	_group.add_child(_label)

	_heading.text = title
	_style_label(_heading, 24, 500)
	_glow(_heading)
	_group.add_child(_heading)
	_style_label(_subheading, 16, 400)
	_subheading.add_theme_color_override("font_color", Color(1, 1, 1, 0.78))
	_group.add_child(_subheading)
	_style_label(_clock, 18, 400)
	_glow(_clock)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_group.add_child(_clock)
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.timeout.connect(_tick)
	_group.add_child(timer)
	timer.start()
	_tick()

	# Tray: a rounded bar along the bottom with a play icon and what A will do.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.30)
	sb.border_color = Color(1, 1, 1, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(TRAY_H / 2))
	sb.content_margin_left = 4
	sb.content_margin_right = 14
	_tray.add_theme_stylebox_override("panel", sb)
	_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_play)
	_style_label(_status, 16, 500)
	_glow(_status)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.clip_text = true
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_status)
	_tray.add_child(row)
	_group.add_child(_tray)
	for box in [_left_hints, _right_hints]:
		box.add_theme_constant_override("separation", 18)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_group.add_child(box)
	_right_hints.alignment = BoxContainer.ALIGNMENT_END

	content.mouse_filter = Control.MOUSE_FILTER_PASS
	content.clip_contents = true
	_group.add_child(content)
	resized.connect(_relayout)
	_relayout()
	set_open(open)
	_build_hints()


func set_open(value: bool) -> void:
	open = value
	_mat.set_shader_parameter("colour", 1.0 if value else 0.0)
	if not is_inside_tree():
		return
	for n in [content, _heading, _subheading, _clock, _tray, _left_hints, _right_hints]:
		n.visible = value
	# Dark name on silver; white on the open blade's coloured hinge.
	_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.8) if value else TAB_INK)
	_tick()


## 1.0 when the blade shows its colour, 0.0 when it is a silver tab.
func colour_amount() -> float:
	return _mat.get_shader_parameter("colour")


## Small text next to the blade name, e.g. "12 games".
func set_subheading(text: String) -> void:
	_subheading.text = text
	if is_inside_tree():
		_relayout()


## What A does right now, shown in the tray, e.g. "Play: Halo". Empty hides the tray.
func set_status(text: String) -> void:
	_status.text = text
	_tray.modulate.a = 1.0 if text != "" else 0.0


## Button hints: [["A", "play"], ["X", "options"], ...]. A goes in the bottom-right corner,
## the rest in the bottom-left.
func set_hints(hints: Array) -> void:
	_hints = hints.duplicate(true)
	if is_inside_tree():
		_build_hints()


func heading_text() -> String:
	return _heading.text


func subheading_text() -> String:
	return _subheading.text


func status_text() -> String:
	return _status.text


func hints_text() -> String:
	return _join(_hints)


func left_hints_text() -> String:
	return _join(_hints.filter(func(h): return h[0] != "A"))


func right_hints_text() -> String:
	return _join(_hints.filter(func(h): return h[0] == "A"))


static func _join(hints: Array) -> String:
	var parts := PackedStringArray()
	for h in hints:
		parts.append("%s %s" % [h[0], h[1]])
	return "  ".join(parts)


## A soft light glow around white text, like the dashboard's lettering.
static func _glow(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.22))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 6)


func _style_label(l: Label, size_px: int, weight: int) -> void:
	l.add_theme_font_override("font", UiStyle.font(weight))
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _tick() -> void:
	if open:
		_clock.text = Time.get_time_string_from_system().substr(0, 5)


func _build_hints() -> void:
	for box in [_left_hints, _right_hints]:
		for c in box.get_children():
			c.queue_free()
	for h in _hints:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in str(h[0]).split(" "):
			row.add_child(ButtonGlyph.new(k))
		var l := Label.new()
		l.text = str(h[1])
		_style_label(l, 15, 500)
		_glow(l)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		(_right_hints if h[0] == "A" else _left_hints).add_child(row)


func _relayout() -> void:
	_glass.position = Vector2.ZERO
	_glass.size = size
	_mat.set_shader_parameter("rect_size", size)
	_mat.set_shader_parameter("tuck", tuck)
	_update_swing_rect()
	_shadow.position = Vector2(-18, 6)
	_shadow.size = Vector2(20, maxf(0.0, size.y - 12))
	# Rotated label: reads top-to-bottom down the tab, near the top.
	_label.position = Vector2(TAB_WIDTH / 2.0 + 14, 18)
	var left := TAB_WIDTH + PAD_X * 0.5
	var inner_w := maxf(0.0, size.x - tuck - left - PAD_X)
	var hs := _heading.get_minimum_size()
	_heading.position = Vector2(left + 4, 16 + (STRIP_H - 16 - hs.y) / 2.0)
	_heading.size = hs
	var ss := _subheading.get_minimum_size()
	_subheading.position = Vector2(left + 4 + hs.x + 14, 16 + (STRIP_H - 16 - ss.y) / 2.0 + 2)
	_subheading.size = ss
	_clock.position = Vector2(left + inner_w * 0.7 - 4, 16 + (STRIP_H - 16 - 28) / 2.0)
	_clock.size = Vector2(inner_w * 0.3, 28)
	content.position = Vector2(left, HEADER_H)
	content.size = Vector2(inner_w, maxf(0.0, size.y - HEADER_H - FOOTER_H))
	var fy := size.y - FOOTER_H
	_tray.position = Vector2(left, fy + 6)
	_tray.size = Vector2(inner_w, TRAY_H)
	var hy := fy + 6 + TRAY_H + 6
	_left_hints.position = Vector2(left + 6, hy)
	_left_hints.size = Vector2(inner_w * 0.6, HINT_H)
	_right_hints.position = Vector2(left + inner_w * 0.4, hy)
	_right_hints.size = Vector2(inner_w * 0.6 - 6, HINT_H)


## Tells the swing shader where the blade is on screen (it moves while blades slide).
func _update_swing_rect() -> void:
	_swing_mat.set_shader_parameter("rect_size", size)
	if is_inside_tree():
		_swing_mat.set_shader_parameter("rect_pos", get_global_transform_with_canvas().origin)


func _process(_delta: float) -> void:
	if swing > 0.0:
		_update_swing_rect()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.x <= TAB_WIDTH or not open:
			tab_pressed.emit(self)
			accept_event()
