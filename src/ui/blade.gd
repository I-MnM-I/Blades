class_name Blade
extends Control
## One blade: a tall translucent panel with its name written up its tab edge. Collapsed blades
## show only the tab; the open blade shows its content.

signal tab_pressed(blade: Blade)

const TAB_WIDTH := 44.0
const FONT_PATH := "res://assets/fonts/Exo2-Variable.ttf"

var title := ""
var color := Color.GRAY
var open := false:
	set = set_open
## Blade-specific UI goes in here.
var content := Control.new()

var _bg := TextureRect.new()
var _edge := ColorRect.new()
var _label := Label.new()


func _init(blade_title := "", blade_color := Color.GRAY) -> void:
	title = blade_title
	color = blade_color
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(color.darkened(0.15), 0.9))
	grad.set_color(1, Color(color.darkened(0.7), 0.82))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 1)
	_bg.texture = gt
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	_edge.color = color.lightened(0.35)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_edge)

	_label.text = title.to_upper()
	if ResourceLoader.exists(FONT_PATH):
		var f := FontVariation.new()
		f.base_font = load(FONT_PATH)
		f.variation_opentype = {"wght": 600}
		_label.add_theme_font_override("font", f)
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_label.rotation_degrees = -90
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

	content.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(content)
	resized.connect(_relayout)
	_relayout()
	set_open(open)


func set_open(value: bool) -> void:
	open = value
	if not is_inside_tree():
		return
	content.visible = value
	_label.modulate.a = 0.75 if value else 1.0


func _relayout() -> void:
	_edge.position = Vector2(0, 0)
	_edge.size = Vector2(3, size.y)
	# Rotated label: reads bottom-to-top along the tab, near the bottom.
	_label.position = Vector2(TAB_WIDTH / 2.0 - 15, size.y - 24)
	content.position = Vector2(TAB_WIDTH, 0)
	content.size = Vector2(maxf(0.0, size.x - TAB_WIDTH), size.y)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.x <= TAB_WIDTH or not open:
			tab_pressed.emit(self)
			accept_event()
