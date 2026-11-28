extends GutTest

var base := ""


func before_each() -> void:
	base = FakeTree.temp_base("case")
	FakeTree.remove(base)
	Paths.override_dir = base


func after_each() -> void:
	FakeTree.remove(base)
	Paths.override_dir = ""


func _game(platform: String, system := "") -> Game:
	var g := Game.new()
	g.id = "case-test"
	g.title = "Some Game"
	g.platform = platform
	g.system = system
	return g


func test_style_per_platform() -> void:
	assert_eq(GameCase.case_style(Game.PLATFORM_360, ""), "green")
	assert_eq(GameCase.case_style(Game.PLATFORM_PS3, ""), "black")
	assert_eq(GameCase.case_style(Game.PLATFORM_SWITCH, "switch"), "red")
	assert_eq(GameCase.case_style(Game.PLATFORM_RETRO, "wii"), "white")
	assert_eq(GameCase.case_style(Game.PLATFORM_RETRO, "gamecube"), "white")
	assert_eq(GameCase.case_style(Game.PLATFORM_RETRO, "psp"), "small")
	assert_eq(GameCase.case_style(Game.PLATFORM_RETRO, "ds"), "small")
	assert_eq(GameCase.case_style(Game.PLATFORM_PC, ""), "dark")
	assert_eq(GameCase.case_style(Game.PLATFORM_RETRO, "snes"), "dark")


func test_small_case_is_shorter() -> void:
	assert_lt(GameCase.case_size("small").y, GameCase.case_size("green").y)


func test_placeholder_when_no_cover() -> void:
	var c := GameCase.new()
	add_child_autofree(c)
	c.setup(_game(Game.PLATFORM_360))
	assert_true(c.is_placeholder())
	assert_true(c.cover_material().albedo_texture is ViewportTexture)
	assert_eq(c.placeholder_title(), "Some Game")


func test_set_cover_replaces_placeholder() -> void:
	var c := GameCase.new()
	add_child_autofree(c)
	c.setup(_game(Game.PLATFORM_360))
	var img := Image.create(8, 12, false, Image.FORMAT_RGB8)
	var tex := ImageTexture.create_from_image(img)
	c.set_cover(tex)
	assert_false(c.is_placeholder())
	assert_eq(c.cover_material().albedo_texture, tex)


func test_cached_cover_loaded_on_setup() -> void:
	DirAccess.make_dir_recursive_absolute(Paths.cache_dir("case-test"))
	Image.create(8, 12, false, Image.FORMAT_RGB8).save_jpg(Paths.cache_dir("case-test") + "/cover.jpg")
	var c := GameCase.new()
	add_child_autofree(c)
	c.setup(_game(Game.PLATFORM_PS3))
	assert_false(c.is_placeholder())


func test_selected_scales_up() -> void:
	var c := GameCase.new()
	add_child_autofree(c)
	c.setup(_game(Game.PLATFORM_360))
	c.selected = true
	await wait_seconds(0.45)
	assert_almost_eq(c.scale.x, 1.25, 0.01)
	assert_almost_eq(c.rotation_degrees.y, 0.0, 0.5)
	c.selected = false
	await wait_seconds(0.45)
	assert_almost_eq(c.scale.x, 1.0, 0.01)


func test_missing_game_is_dimmed() -> void:
	var c := GameCase.new()
	add_child_autofree(c)
	var g := _game(Game.PLATFORM_360)
	g.missing = true
	c.setup(g)
	assert_lt(c.cover_material().albedo_color.v, 0.6)


func test_selected_pose_uses_select_yaw() -> void:
	var c := GameCase.new()
	add_child_autofree(c)
	c.select_yaw_deg = -16.0
	c.setup(_game(Game.PLATFORM_360))
	c.snap(true)
	assert_almost_eq(c.rotation_degrees.y, -16.0, 0.001)
