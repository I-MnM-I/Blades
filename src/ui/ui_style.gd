class_name UiStyle
## Shared look for the dashboard: one font, one spacing step, one corner radius and one theme
## for every standard control, so nothing falls back to Godot's default widgets.

const FONT_PATH := "res://assets/fonts/Signika-Variable.ttf"
const STEP := 8.0      # spacing grid
const RADIUS := 6      # corners on controls
const INK := Color("#15181d")              # dark text on light fills
const TEXT := Color(1, 1, 1, 0.92)
const TEXT_DIM := Color(1, 1, 1, 0.62)
const FIELD := Color(0, 0, 0, 0.28)
const FIELD_HOVER := Color(0, 0, 0, 0.38)
const LINE := Color(1, 1, 1, 0.22)

static var _fonts := {}


## The UI font at a given weight (100-900), or the engine fallback if the font is missing.
static func font(weight := 400) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var f: Font = ThemeDB.fallback_font
	if ResourceLoader.exists(FONT_PATH):
		var v := FontVariation.new()
		v.base_font = load(FONT_PATH)
		v.variation_opentype = {"wght": weight}
		f = v
	_fonts[weight] = f
	return f


static func box(bg: Color, border := Color(0, 0, 0, 0), radius := RADIUS) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border.a > 0:
		sb.border_color = border
		sb.set_border_width_all(1)
	sb.content_margin_left = STEP * 1.5
	sb.content_margin_right = STEP * 1.5
	sb.content_margin_top = STEP
	sb.content_margin_bottom = STEP
	return sb


## Draws a sunken, bevelled panel: a dark glassy fill, a shadow
## line inside the top edge, a highlight inside the bottom edge and a light outline.
static func draw_panel(ci: CanvasItem, r: Rect2, radius := 8) -> void:
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0, 0, 0, 0.24)
	fill.set_corner_radius_all(radius)
	ci.draw_style_box(fill, r)
	var x0 := r.position.x + radius
	var x1 := r.end.x - radius
	ci.draw_line(Vector2(x0, r.position.y + 1.5), Vector2(x1, r.position.y + 1.5), Color(0, 0, 0, 0.35), 2.0)
	ci.draw_line(Vector2(x0, r.end.y - 1.5), Vector2(x1, r.end.y - 1.5), Color(1, 1, 1, 0.45), 1.0)
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.border_color = Color(1, 1, 1, 0.32)
	edge.set_border_width_all(1)
	edge.set_corner_radius_all(radius)
	ci.draw_style_box(edge, r)


## Theme for settings and dialogs: flat dark fields, a white fill for hover and focus.
static func make_theme(font_size := 18) -> Theme:
	var t := Theme.new()
	t.default_font = font(400)
	t.default_font_size = font_size
	var normal := box(FIELD)
	var hover := box(FIELD_HOVER)
	var pressed := box(Color(1, 1, 1, 0.85))
	var focus := box(Color(0, 0, 0, 0), Color(1, 1, 1, 0.9))
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, box(Color(0, 0, 0, 0.12)))
		t.set_stylebox("focus", type, focus)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, INK)
		t.set_color("font_hover_pressed_color", type, INK)
		t.set_color("font_focus_color", type, Color.WHITE)
	t.set_stylebox("normal", "LineEdit", box(FIELD, LINE))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), Color(1, 1, 1, 0.9)))
	t.set_stylebox("read_only", "LineEdit", box(Color(0, 0, 0, 0.12)))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(1, 1, 1, 0.4))
	t.set_color("caret_color", "LineEdit", Color.WHITE)
	t.set_color("selection_color", "LineEdit", Color(1, 1, 1, 0.3))
	var empty := StyleBoxEmpty.new()
	t.set_stylebox("normal", "CheckButton", empty)
	t.set_stylebox("hover", "CheckButton", box(Color(1, 1, 1, 0.06)))
	t.set_stylebox("pressed", "CheckButton", empty)
	t.set_stylebox("hover_pressed", "CheckButton", box(Color(1, 1, 1, 0.06)))
	t.set_stylebox("focus", "CheckButton", focus)
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_color("font_hover_color", "CheckButton", Color.WHITE)
	t.set_color("font_pressed_color", "CheckButton", TEXT)
	t.set_color("font_hover_pressed_color", "CheckButton", Color.WHITE)
	t.set_color("font_focus_color", "CheckButton", Color.WHITE)
	t.set_stylebox("slider", "HSlider", _thin(Color(1, 1, 1, 0.18), 2, 2))
	t.set_stylebox("grabber_area", "HSlider", _thin(Color(1, 1, 1, 0.85), 2, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", _thin(Color(1, 1, 1, 0.85), 2, 2))
	t.set_stylebox("grabber", "VScrollBar", _thin(Color(1, 1, 1, 0.25), 3))
	t.set_stylebox("grabber_highlight", "VScrollBar", _thin(Color(1, 1, 1, 0.45), 3))
	t.set_stylebox("grabber_pressed", "VScrollBar", _thin(Color(1, 1, 1, 0.6), 3))
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	t.set_color("font_color", "Label", TEXT)
	return t


## A box with no inner margin (slider tracks, scrollbar thumbs); `v` pads it vertically.
static func _thin(bg: Color, radius: int, v := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_top = v
	sb.content_margin_bottom = v
	return sb
