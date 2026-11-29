class_name PlayIcon
extends Control
## A round glossy button with a play triangle, at the start of the blade's tray.

const SIZE := 26.0


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := Vector2(SIZE, SIZE) / 2.0
	draw_circle(c, SIZE / 2.0, Color(1, 1, 1, 0.18))
	draw_arc(c, SIZE / 2.0 - 0.5, 0, TAU, 40, Color(1, 1, 1, 0.75), 1.2, true)
	draw_circle(c - Vector2(0, 3), SIZE / 2.0 - 5, Color(1, 1, 1, 0.12))
	var t := PackedVector2Array([c + Vector2(-3, -6), c + Vector2(-3, 6), c + Vector2(6, 0)])
	draw_colored_polygon(t, Color.WHITE)
