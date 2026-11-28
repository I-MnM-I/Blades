class_name Blade
extends Control
## One blade: a tall glossy glass panel with its name written up its tab edge. Collapsed blades
## show only the tab; the open blade shows a header (name, a count, the clock), its content and
## a footer of button hints.

signal tab_pressed(blade: Blade)

const TAB_WIDTH := 46.0
const HEADER_H := 92.0
const FOOTER_H := 58.0
const PAD_X := 26.0
const FONT_PATH := "res://assets/fonts/Exo2-Variable.ttf"
const SHADER := preload("res://assets/shaders/blade.gdshader")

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
var _shadow := TextureRect.new()
var _label := Label.new()
var _heading := Label.new()
var _subheading := Label.new()
var _clock := Label.new()
var _footer := HBoxContainer.new()
var _hints: Array = []
var _font: Font


func _init(blade_title := "", blade_color := Color.GRAY) -> void:
	title = blade_title
	color = blade_color
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)


func _ready() -> void:
	# Soft shadow cast to the left onto the blade underneath.
	var sg := Gradient.new()
	sg.set_color(0, Color(0, 0, 0, 0))
	sg.set_color(1, Color(0, 0, 0, 0.38))
	var st := GradientTexture2D.new()
	st.gradient = sg
	st.fill_to = Vector2(1, 0)
	_shadow.texture = st
	_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shadow)

	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("tint", color)
	_glass.material = mat
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glass)

	_label.text = title.to_lower()
	_style_label(_label, 23, 600)
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	_label.rotation_degrees = -90
	add_child(_label)

	_heading.text = title.to_lower()
	_style_label(_heading, 44, 300)
	_heading.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	add_child(_heading)
	_style_label(_subheading, 17, 500)
	_subheading.modulate.a = 0.75
	add_child(_subheading)
	_style_label(_clock, 22, 400)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock.modulate.a = 0.85
	add_child(_clock)
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.timeout.connect(_tick)
	add_child(timer)
	timer.start()
	_tick()

	_footer.add_theme_constant_override("separation", 22)
	_footer.alignment = BoxContainer.ALIGNMENT_BEGIN
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_footer)

	content.mouse_filter = Control.MOUSE_FILTER_PASS
	content.clip_contents = true
	add_child(content)
	resized.connect(_relayout)
	_relayout()
	set_open(open)
	_build_hints()


func set_open(value: bool) -> void:
	open = value
	if not is_inside_tree():
		return
	for n in [content, _heading, _subheading, _clock, _footer]:
		n.visible = value
	_label.modulate.a = 0.55 if value else 1.0


## Small line under the blade name, e.g. "12 games".
func set_subheading(text: String) -> void:
	_subheading.text = text


## Button hints for the footer: [["A", "play"], ["X", "options"], ...].
func set_hints(hints: Array) -> void:
	_hints = hints.duplicate(true)
	if is_inside_tree():
		_build_hints()


func heading_text() -> String:
	return _heading.text


func subheading_text() -> String:
	return _subheading.text


func hints_text() -> String:
	var parts := PackedStringArray()
	for h in _hints:
		parts.append("%s %s" % [h[0], h[1]])
	return "  ".join(parts)


func _style_label(l: Label, size_px: int, weight: int) -> void:
	if _font:
		var f := FontVariation.new()
		f.base_font = _font
		f.variation_opentype = {"wght": weight}
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _tick() -> void:
	if open:
		_clock.text = Time.get_time_string_from_system().substr(0, 5)


func _build_hints() -> void:
	for c in _footer.get_children():
		c.queue_free()
	for h in _hints:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in str(h[0]).split(" "):
			row.add_child(_badge(k))
		var l := Label.new()
		l.text = str(h[1])
		_style_label(l, 18, 500)
		row.add_child(l)
		_footer.add_child(row)


## A round (or pill-shaped, for two letters) white badge with a dark letter.
func _badge(letter: String) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.92)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 8 if letter.length() > 1 else 0
	sb.content_margin_right = sb.content_margin_left
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(28, 28)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = letter
	_style_label(l, 15, 700)
	l.add_theme_color_override("font_color", Color("#15181d"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _relayout() -> void:
	_glass.position = Vector2.ZERO
	_glass.size = size
	(_glass.material as ShaderMaterial).set_shader_parameter("rect_size", size)
	_shadow.position = Vector2(-20, 6)
	_shadow.size = Vector2(22, maxf(0.0, size.y - 12))
	# Rotated label: reads bottom-to-top along the tab, near the bottom.
	_label.position = Vector2(TAB_WIDTH / 2.0 - 16, size.y - 26)
	var left := TAB_WIDTH + PAD_X * 0.5
	var inner_w := maxf(0.0, size.x - tuck - left - PAD_X)
	_heading.position = Vector2(left, 14)
	_heading.size = Vector2(inner_w * 0.7, 54)
	_subheading.position = Vector2(left + 2, 68)
	_subheading.size = Vector2(inner_w * 0.7, 24)
	_clock.position = Vector2(left + inner_w * 0.7, 26)
	_clock.size = Vector2(inner_w * 0.3, 30)
	content.position = Vector2(left, HEADER_H)
	content.size = Vector2(inner_w, maxf(0.0, size.y - HEADER_H - FOOTER_H))
	_footer.position = Vector2(left + 2, size.y - FOOTER_H + 14)
	_footer.size = Vector2(inner_w, 30)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.x <= TAB_WIDTH or not open:
			tab_pressed.emit(self)
			accept_event()
