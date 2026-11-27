class_name Modal
extends Control
## Base for popups: dims the dashboard, shows a centred panel, closes on B / Esc / clicking
## outside. Controller focus moves between the buttons inside.

signal closed

const FONT_PATH := "res://assets/fonts/Exo2-Variable.ttf"

var box := VBoxContainer.new()
var panel := PanelContainer.new()
var panel_width := 560.0


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close())
	add_child(dim)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1d222b")
	sb.border_color = Color(1, 1, 1, 0.15)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(panel)
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	if ResourceLoader.exists(FONT_PATH):
		var t := Theme.new()
		t.default_font = load(FONT_PATH)
		t.default_font_size = 18
		theme = t


func open() -> void:
	visible = true
	panel.custom_minimum_size.x = panel_width
	panel.reset_size()
	_center.call_deferred()
	_focus_first.call_deferred()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _center() -> void:
	panel.reset_size()
	panel.position = (size - panel.size) / 2.0


func _focus_first() -> void:
	for c in _all(box):
		if c is Control and c.focus_mode != Control.FOCUS_NONE and c.visible:
			c.grab_focus()
			return


func _all(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("back")):
		close()
		if is_inside_tree():
			get_viewport().set_input_as_handled()


func heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	return l


func button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 40
	b.pressed.connect(on_press)
	box.add_child(b)
	return b


func clear() -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
