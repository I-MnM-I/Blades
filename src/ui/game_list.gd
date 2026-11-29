class_name GameList
extends Control
## The games in a blade as a framed menu of row strips. The selected row lights up white with
## dark text. Scrolls to keep the selection in view.

signal selection_changed(game: Game)
signal activated(game: Game)

const ROW_H := 44.0
const PAD := 8.0       # space above the first row and below the last
const INSET := 8.0     # rows sit this far inside the frame
const BAR_PAD := 12.0  # text inset inside a row
const TEXT_X := INSET + BAR_PAD
const FONT_SIZE := 20

var selected_index := 0
## First row shown at the top of the panel.
var top_row := 0

var _games: Array[Game] = []
var _font := UiStyle.font(400)
var _bold := UiStyle.font(600)
var _bar := StyleBoxFlat.new()
var _strip := StyleBoxFlat.new()
var _frame := UiStyle.frame()


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.bg_color = Color(1, 1, 1, 0.95)
	_bar.set_corner_radius_all(4)
	_bar.shadow_color = Color(1, 1, 1, 0.35)
	_bar.shadow_size = 6
	_strip.bg_color = Color(1, 1, 1, 0.08)
	_strip.set_corner_radius_all(4)
	resized.connect(func():
		_scroll_into_view()
		queue_redraw())


func show_games(games: Array[Game]) -> void:
	var keep_id := selected_game().id if selected_game() else ""
	_games = games.duplicate()
	selected_index = 0
	top_row = 0
	for i in _games.size():
		if _games[i].id == keep_id:
			selected_index = i
	_scroll_into_view()
	queue_redraw()


func count() -> int:
	return _games.size()


func game_at(i: int) -> Game:
	return _games[i]


func selected_game() -> Game:
	if selected_index < 0 or selected_index >= _games.size():
		return null
	return _games[selected_index]


func select(index: int) -> void:
	if _games.is_empty():
		return
	var i := clampi(index, 0, _games.size() - 1)
	if i == selected_index:
		return
	selected_index = i
	_scroll_into_view()
	queue_redraw()
	selection_changed.emit(selected_game())


func activate() -> void:
	var g := selected_game()
	if g:
		activated.emit(g)


## How many whole rows fit in the panel.
func visible_rows() -> int:
	return maxi(1, int((size.y - PAD * 2) / ROW_H))


## The game row under a local position, or -1.
func row_at(pos: Vector2) -> int:
	if pos.y < PAD or pos.x < 0 or pos.x > size.x:
		return -1
	var i := top_row + int((pos.y - PAD) / ROW_H)
	return i if i < _games.size() else -1


func _scroll_into_view() -> void:
	var rows := visible_rows()
	if selected_index < top_row:
		top_row = selected_index
	elif selected_index >= top_row + rows:
		top_row = selected_index - rows + 1
	top_row = clampi(top_row, 0, maxi(0, _games.size() - rows))


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			select(selected_index - 1)
		MOUSE_BUTTON_WHEEL_DOWN:
			select(selected_index + 1)
		MOUSE_BUTTON_LEFT:
			var i := row_at(event.position)
			if i == -1:
				return
			if event.double_click and i == selected_index:
				activate()
			else:
				select(i)
		_:
			return
	accept_event()


func _draw() -> void:
	draw_style_box(_frame, Rect2(Vector2.ZERO, size))
	if _games.is_empty():
		_text("No games here", Vector2(TEXT_X, PAD + ROW_H * 0.66), UiStyle.TEXT_DIM, _font)
		return
	var rows := visible_rows()
	for r in rows:
		var i := top_row + r
		if i >= _games.size():
			break
		var g := _games[i]
		var y := PAD + r * ROW_H
		var color := UiStyle.TEXT
		var row := Rect2(Vector2(INSET, y + 2), Vector2(size.x - INSET * 2, ROW_H - 4))
		if i == selected_index:
			draw_style_box(_bar, row)
			color = UiStyle.INK
		else:
			draw_style_box(_strip, row)
		if g.missing or g.hidden:
			color.a *= 0.55
		_text(str(g.effective("title")), Vector2(TEXT_X, y + ROW_H * 0.66), color, _bold if i == selected_index else _font)
	# Small arrows when there is more above or below.
	if top_row > 0:
		_arrow(PAD * 0.5, true)
	if top_row + rows < _games.size():
		_arrow(size.y - PAD * 0.5, false)


func _text(t: String, at: Vector2, color: Color, font: Font) -> void:
	var w := size.x - at.x - TEXT_X
	# Long titles end in an ellipsis instead of running off the panel.
	if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > w:
		while t.length() > 1 and font.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > w:
			t = t.left(-1)
		t = t.strip_edges() + "…"
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)


func _arrow(y: float, up: bool) -> void:
	var cx := size.x / 2.0
	var d := -4.0 if up else 4.0
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 7, y - d), Vector2(cx + 7, y - d), Vector2(cx, y + d)]), UiStyle.TEXT_DIM)
