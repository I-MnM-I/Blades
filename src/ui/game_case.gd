class_name GameCase
extends Node3D
## One 3D game case: a coloured shell with a plain header band and the cover on the front.
## Original design: no console logos or wordmarks anywhere.

const FONT_PATH := "res://assets/fonts/Exo2-Variable.ttf"
const SELECT_SCALE := 1.25
const TWEEN_TIME := 0.3

## Shell colour, band colour, size by style.
const STYLES := {
	"green": {"shell": Color("#3f8f2a"), "band": Color("#86d14f"), "size": Vector3(0.135, 0.19, 0.015)},
	"black": {"shell": Color("#141416"), "band": Color("#3a3d44"), "size": Vector3(0.135, 0.17, 0.014)},
	"red": {"shell": Color("#c4161c"), "band": Color("#f0f0f0"), "size": Vector3(0.105, 0.17, 0.011)},
	"white": {"shell": Color("#e9eaec"), "band": Color("#c9ccd2"), "size": Vector3(0.135, 0.19, 0.015)},
	"dark": {"shell": Color("#23262d"), "band": Color("#8e63c7"), "size": Vector3(0.135, 0.19, 0.015)},
	"small": {"shell": Color("#2b2e35"), "band": Color("#9aa0aa"), "size": Vector3(0.1, 0.17 * 0.74, 0.012)},
}

## Angle this case rests at when not selected; a new case turns in from it.
var rest_yaw_deg := -25.0
## Angle this case turns to when selected; a slight turn shows it is a box, not a picture.
var select_yaw_deg := 0.0
var selected := false:
	set = set_selected

var game: Game
var _style := "dark"
var _cover_mat := StandardMaterial3D.new()
var _placeholder: SubViewport
var _placeholder_label: Label
var _is_placeholder := true
var _shine: MeshInstance3D
var _tween: Tween
var _snapping := false


static func case_style(platform: String, system: String) -> String:
	match system:
		"switch": return "red"
		"wii", "gamecube": return "white"
		"psp", "ds": return "small"
	match platform:
		Game.PLATFORM_360: return "green"
		Game.PLATFORM_PS3: return "black"
		Game.PLATFORM_SWITCH: return "red"
	return "dark"


static func case_size(style: String) -> Vector3:
	return STYLES.get(style, STYLES["dark"])["size"]


func setup(g: Game) -> void:
	game = g
	_style = case_style(str(g.effective("platform")), g.system)
	for c in get_children():
		c.queue_free()
	_build()
	var tex := Fetcher.load_cover(g.id)
	if tex:
		set_cover(tex)
	else:
		_show_placeholder()
	_cover_mat.albedo_color = Color(0.45, 0.45, 0.45) if g.missing else Color.WHITE
	rotation_degrees.y = rest_yaw_deg


func set_cover(tex: Texture2D) -> void:
	_cover_mat.albedo_texture = tex
	_is_placeholder = false


func is_placeholder() -> bool:
	return _is_placeholder


func cover_material() -> StandardMaterial3D:
	return _cover_mat


func placeholder_title() -> String:
	return _placeholder_label.text if _placeholder_label else ""


func set_selected(value: bool) -> void:
	selected = value
	if _snapping or not is_inside_tree():
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var s := SELECT_SCALE if value else 1.0
	_tween.tween_property(self, "scale", Vector3.ONE * s, TWEEN_TIME)
	_tween.tween_property(self, "rotation_degrees:y", select_yaw_deg if value else rest_yaw_deg, TWEEN_TIME)
	if value and _shine:
		_sweep_shine()


## Jump straight to the selected/unselected pose with no animation.
func snap(value: bool) -> void:
	if _tween:
		_tween.kill()
		_tween = null
	_snapping = true
	selected = value
	_snapping = false
	scale = Vector3.ONE * (SELECT_SCALE if value else 1.0)
	rotation_degrees.y = select_yaw_deg if value else rest_yaw_deg


func _exit_tree() -> void:
	if _tween:
		_tween.kill()


func _build() -> void:
	var st: Dictionary = STYLES[_style]
	var size: Vector3 = st["size"]
	var band_h := size.y * 0.075

	var shell_mat := StandardMaterial3D.new()
	shell_mat.albedo_color = st["shell"]
	shell_mat.roughness = 0.35
	shell_mat.clearcoat_enabled = true
	shell_mat.clearcoat = 0.6
	_add_box(Vector3.ZERO, size, shell_mat)

	# Spine edge, slightly darker.
	var spine_mat := shell_mat.duplicate()
	spine_mat.albedo_color = (st["shell"] as Color).darkened(0.25)
	_add_box(Vector3(-size.x / 2.0 + 0.001, 0, 0), Vector3(0.002, size.y, size.z + 0.0004), spine_mat)

	# Plain header band across the top of the front.
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = st["band"]
	band_mat.roughness = 0.4
	_add_box(Vector3(0, size.y / 2.0 - band_h / 2.0 - 0.003, size.z / 2.0), Vector3(size.x * 0.94, band_h, 0.0008), band_mat)

	# Cover art under the band.
	_cover_mat.roughness = 0.25
	_cover_mat.metallic_specular = 0.6
	var cover := MeshInstance3D.new()
	var quad := QuadMesh.new()
	var cover_h := size.y - band_h - 0.012
	quad.size = Vector2(size.x * 0.94, cover_h)
	cover.mesh = quad
	cover.material_override = _cover_mat
	cover.position = Vector3(0, -band_h / 2.0 - 0.002, size.z / 2.0 + 0.0006)
	add_child(cover)

	# Light sweep shown when the case is selected.
	_shine = MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(size.x * 0.25, size.y * 1.1)
	_shine.mesh = sq
	var shine_mat := StandardMaterial3D.new()
	shine_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine_mat.albedo_color = Color(1, 1, 1, 0.0)
	_shine.material_override = shine_mat
	_shine.position = Vector3(-size.x, 0, size.z / 2.0 + 0.0012)
	_shine.rotation_degrees.z = -18
	_shine.visible = false
	add_child(_shine)


func _add_box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = pos
	add_child(m)


func _sweep_shine() -> void:
	var size := case_size(_style)
	var mat: StandardMaterial3D = _shine.material_override
	_shine.visible = true
	_shine.position.x = -size.x
	mat.albedo_color.a = 0.35
	var t := create_tween()
	t.tween_property(_shine, "position:x", size.x, 0.6).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.6)
	t.tween_callback(func(): _shine.visible = false)


func _show_placeholder() -> void:
	var st: Dictionary = STYLES[_style]
	_placeholder = SubViewport.new()
	_placeholder.size = Vector2i(270, 360)
	_placeholder.transparent_bg = false
	_placeholder.render_target_update_mode = SubViewport.UPDATE_ONCE
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, (st["band"] as Color).lightened(0.1))
	grad.set_color(1, (st["shell"] as Color).darkened(0.35))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0.4, 1)
	gt.width = 270
	gt.height = 360
	bg.texture = gt
	bg.size = Vector2(270, 360)
	_placeholder.add_child(bg)
	_placeholder_label = Label.new()
	_placeholder_label.text = str(game.effective("title"))
	_placeholder_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_placeholder_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placeholder_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_placeholder_label.position = Vector2(16, 16)
	_placeholder_label.size = Vector2(238, 328)
	if ResourceLoader.exists(FONT_PATH):
		_placeholder_label.add_theme_font_override("font", load(FONT_PATH))
	_placeholder_label.add_theme_font_size_override("font_size", 34)
	_placeholder_label.add_theme_color_override("font_color", Color.WHITE)
	_placeholder_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_placeholder.add_child(_placeholder_label)
	add_child(_placeholder)
	_cover_mat.albedo_texture = _placeholder.get_texture()
	_is_placeholder = true
