class_name ButtonGlyph
extends Control
## A small round controller button with a gloss highlight and its letter: green A, red B, blue X,
## yellow Y. Shoulder buttons (LB, RB) are dark pills. Drawn in code; no images.

const SIZE := 24.0
const SHOULDER := Color("#3a3f47")
const COLORS := {
	"A": Color("#4fae2c"),
	"B": Color("#d4362c"),
	"X": Color("#2f6fd0"),
	"Y": Color("#e8b818"),
}

var letter := ""


static func color_for(key: String) -> Color:
	return COLORS.get(key, SHOULDER)


func _init(key := "") -> void:
	letter = key
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(SIZE if key.length() <= 1 else SIZE + 12, SIZE)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, custom_minimum_size)
	var body := StyleBoxFlat.new()
	body.bg_color = color_for(letter)
	body.set_corner_radius_all(int(SIZE / 2))
	body.border_color = Color(0, 0, 0, 0.35)
	body.set_border_width_all(1)
	draw_style_box(body, r)
	# Gloss over the top half.
	var gloss := StyleBoxFlat.new()
	gloss.bg_color = Color(1, 1, 1, 0.38)
	gloss.corner_radius_top_left = int(SIZE / 2 - 2)
	gloss.corner_radius_top_right = int(SIZE / 2 - 2)
	gloss.corner_radius_bottom_left = 4
	gloss.corner_radius_bottom_right = 4
	draw_style_box(gloss, Rect2(r.position + Vector2(3, 2), Vector2(r.size.x - 6, r.size.y * 0.45)))
	var f := UiStyle.font(700)
	var fs := 13 if letter.length() <= 1 else 11
	var w := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := (r.size.y + f.get_ascent(fs) - f.get_descent(fs)) / 2.0
	draw_string(f, Vector2((r.size.x - w) / 2.0, base + 1), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.35))
	draw_string(f, Vector2((r.size.x - w) / 2.0, base), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
