class_name BevelPanel
extends Control
## A sunken panel on a blade: darker inside, shadow along the top edge, light along the bottom.

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	UiStyle.draw_panel(self, Rect2(Vector2.ZERO, size))
