class_name Blade
extends Control
## One blade. Closed, it is a silver tab with its name written up the edge. Open, it turns its
## own colour and shows a title strip (name, game count, clock), its content and a tray along
## the bottom with what A will do and the button hints.

signal tab_pressed(blade: Blade)

const TAB_WIDTH := 46.0
const STRIP_H := 52.0   # title strip
const HEADER_H := 68.0  # strip plus the gap under it
const FOOTER_H := 64.0  # tray plus its margins
const TRAY_H := 40.0
const PAD_X := 24.0
const SHADER := preload("res://assets/shaders/blade.gdshader")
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
## Blade-specific UI goes in here.
var content := Control.new()

var _glass := ColorRect.new()
var _mat := ShaderMaterial.new()
var _shadow := TextureRect.new()
var _label := Label.new()
var _heading := Label.new()
var _subheading := Label.new()
var _clock := Label.new()
var _tray := PanelContainer.new()
var _status := Label.new()
var _hint_row := HBoxContainer.new()
var _hints: Array = []


func _init(blade_title := "", blade_color := Color.GRAY) -> void:
	title = blade_title
	color = blade_color
	mouse_filter = Control.MOUSE_FILTER_STOP
	_mat.shader = SHADER
	_mat.set_shader_parameter("tint", color)
	_mat.set_shader_parameter("tab_w", TAB_WIDTH)
	_mat.set_shader_parameter("colour", 0.0)


func _ready() -> void:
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
	add_child(_shadow)

	_glass.material = _mat
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glass)

	_label.text = title.to_lower()
	_style_label(_label, 20, 500)
	_label.rotation_degrees = 90
	add_child(_label)

	_heading.text = title
	_style_label(_heading, 26, 500)
	_heading.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.25))
	_heading.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_heading)
	_style_label(_subheading, 17, 400)
	_subheading.add_theme_color_override("font_color", Color(1, 1, 1, 0.72))
	add_child(_subheading)
	_style_label(_clock, 20, 400)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	add_child(_clock)
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.timeout.connect(_tick)
	add_child(timer)
	timer.start()
	_tick()

	# Tray: a rounded bar along the bottom.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.28)
	sb.border_color = Color(1, 1, 1, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(TRAY_H / 2))
	sb.content_margin_left = 18
	sb.content_margin_right = 10
	_tray.add_theme_stylebox_override("panel", sb)
	_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(_status, 17, 500)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.clip_text = true
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_status)
	_hint_row.add_theme_constant_override("separation", 20)
	_hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_hint_row)
	_tray.add_child(row)
	add_child(_tray)

	content.mouse_filter = Control.MOUSE_FILTER_PASS
	content.clip_contents = true
	add_child(content)
	resized.connect(_relayout)
	_relayout()
	set_open(open)
	_build_hints()


func set_open(value: bool) -> void:
	open = value
	_mat.set_shader_parameter("colour", 1.0 if value else 0.0)
	_mat.set_shader_parameter("header_h", STRIP_H if value else -10.0)
	if not is_inside_tree():
		return
	for n in [content, _heading, _subheading, _clock, _tray]:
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


## What A does right now, shown at the left of the tray, e.g. "Play Halo". Empty hides it.
func set_status(text: String) -> void:
	_status.text = text


## Button hints for the tray: [["A", "play"], ["X", "options"], ...].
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
	var parts := PackedStringArray()
	for h in _hints:
		parts.append("%s %s" % [h[0], h[1]])
	return "  ".join(parts)


func _style_label(l: Label, size_px: int, weight: int) -> void:
	l.add_theme_font_override("font", UiStyle.font(weight))
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _tick() -> void:
	if open:
		_clock.text = Time.get_time_string_from_system().substr(0, 5)


func _build_hints() -> void:
	for c in _hint_row.get_children():
		c.queue_free()
	for h in _hints:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in str(h[0]).split(" "):
			row.add_child(_badge(k))
		var l := Label.new()
		l.text = str(h[1])
		_style_label(l, 16, 400)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		_hint_row.add_child(row)


## A round (or pill-shaped, for two letters) white badge with a dark letter.
func _badge(letter: String) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.92)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 6 if letter.length() > 1 else 0
	sb.content_margin_right = sb.content_margin_left
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(24, 24)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = letter
	_style_label(l, 13, 700)
	l.add_theme_color_override("font_color", UiStyle.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _relayout() -> void:
	_glass.position = Vector2.ZERO
	_glass.size = size
	_mat.set_shader_parameter("rect_size", size)
	_shadow.position = Vector2(-18, 6)
	_shadow.size = Vector2(20, maxf(0.0, size.y - 12))
	# Rotated label: reads top-to-bottom down the tab, near the top.
	_label.position = Vector2(TAB_WIDTH / 2.0 + 14, 18)
	var left := TAB_WIDTH + PAD_X * 0.5
	var inner_w := maxf(0.0, size.x - tuck - left - PAD_X)
	var hs := _heading.get_minimum_size()
	_heading.position = Vector2(left, (STRIP_H - hs.y) / 2.0)
	_heading.size = hs
	var ss := _subheading.get_minimum_size()
	_subheading.position = Vector2(left + hs.x + 14, (STRIP_H - ss.y) / 2.0 + 2)
	_subheading.size = ss
	_clock.position = Vector2(left + inner_w * 0.7, (STRIP_H - 28) / 2.0)
	_clock.size = Vector2(inner_w * 0.3, 28)
	content.position = Vector2(left, HEADER_H)
	content.size = Vector2(inner_w, maxf(0.0, size.y - HEADER_H - FOOTER_H))
	_tray.position = Vector2(left, size.y - FOOTER_H + (FOOTER_H - TRAY_H) / 2.0)
	_tray.size = Vector2(inner_w, TRAY_H)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.x <= TAB_WIDTH or not open:
			tab_pressed.emit(self)
			accept_event()
