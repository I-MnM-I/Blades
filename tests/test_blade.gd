extends GutTest


func _blade(hints: Array) -> Blade:
	var b := Blade.new("Xbox 360", Color.GREEN)
	add_child_autofree(b)
	b.size = Vector2(1000, 600)
	b.open = true
	b.set_hints(hints)
	return b


func test_a_goes_right_and_the_rest_left() -> void:
	var b := _blade([["A", "play"], ["X", "options"], ["LB RB", "blades"]])
	assert_eq(b.right_hints_text(), "A play")
	assert_eq(b.left_hints_text(), "X options  LB RB blades")


func test_face_buttons_have_their_own_colours() -> void:
	var cols := [ButtonGlyph.color_for("A"), ButtonGlyph.color_for("B"), ButtonGlyph.color_for("X"), ButtonGlyph.color_for("Y")]
	for i in cols.size():
		for j in range(i + 1, cols.size()):
			assert_ne(cols[i], cols[j])
	assert_eq(ButtonGlyph.color_for("LB"), ButtonGlyph.SHOULDER)


func test_depth_clamps() -> void:
	var b := _blade([])
	b.depth = 3.0
	assert_eq(b.depth, 1.0)
	b.depth = -1.0
	assert_eq(b.depth, 0.0)


func test_swing_projection_round_trips() -> void:
	# A point on the blade, swung away, projects onto the screen; unswing maps it back.
	var w := 800.0
	var h := 600.0
	for angle in [0.0, 25.0, 60.0, 80.0]:
		for p in [Vector2(0, 0), Vector2(400, 300), Vector2(799, 10), Vector2(200, 590)]:
			var screen: Vector2 = Blade.swing_point(p, angle, Vector2(w, h))
			var back: Vector2 = Blade.unswing_point(screen, angle, Vector2(w, h))
			assert_almost_eq(back.x, p.x, 0.01, "x at %s°" % angle)
			assert_almost_eq(back.y, p.y, 0.01, "y at %s°" % angle)


func test_swung_blade_gets_narrower_and_the_hinge_stays_put() -> void:
	var size := Vector2(800, 600)
	assert_eq(Blade.swing_point(Vector2(0, 300), 60.0, size), Vector2(0, 300), "hinge edge does not move")
	var far: Vector2 = Blade.swing_point(Vector2(800, 0), 60.0, size)
	assert_lt(far.x, 800.0 * 0.6, "far edge moves in")
	assert_gt(far.y, 0.0, "far edge shrinks toward the middle (perspective)")


func test_swing_sets_the_shader_angle() -> void:
	var b := _blade([])
	b.swing = 45.0
	assert_eq(b.swing_material().get_shader_parameter("angle"), 45.0)
	b.swing = 0.0
	assert_eq(b.swing_material().get_shader_parameter("angle"), 0.0)


func test_clicks_reach_controls_inside_the_blade() -> void:
	# A private viewport so nothing else on screen can catch the click.
	var vp := SubViewport.new()
	vp.size = Vector2i(1000, 700)
	vp.gui_disable_input = false
	add_child_autofree(vp)
	var b := Blade.new("Xbox 360", Color.GREEN)
	vp.add_child(b)
	b.size = Vector2(1000, 700)
	b.open = true
	var l := GameList.new()
	b.content.add_child(l)
	l.size = b.content.size
	var games: Array[Game] = []
	for i in 3:
		var g := Game.new()
		g.id = "c%d" % i
		g.title = "C %d" % i
		games.append(g)
	l.show_games(games)
	await wait_process_frames(2)
	var at := l.get_global_rect().position + Vector2(60, GameList.PAD + GameList.ROW_H * 1.5)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		vp.push_input(e)
	await wait_process_frames(2)
	assert_eq(l.selected_index, 1, "click reached the list inside the blade")
