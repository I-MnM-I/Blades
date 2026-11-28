class_name Backdrop
extends ColorRect
## The glowing backdrop behind the blades. Its tint follows the open blade.

const SHADER := preload("res://assets/shaders/backdrop.gdshader")
const FADE_TIME := 0.5

var tint := Color("#3a6fd8")
var _tween: Tween


func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(func(): mat.set_shader_parameter("rect_size", size))
	_apply(tint)


func set_tint(c: Color, animate := true) -> void:
	if _tween:
		_tween.kill()
	if animate and is_inside_tree():
		_tween = create_tween()
		_tween.tween_method(_apply, tint, c, FADE_TIME)
	else:
		_apply(c)


func _apply(c: Color) -> void:
	tint = c
	if material:
		(material as ShaderMaterial).set_shader_parameter("tint", c)
