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
