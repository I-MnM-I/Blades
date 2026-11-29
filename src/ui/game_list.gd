class_name GameList
extends Control
## The games in a blade as a sunken panel of rows, each with a small cover (or a mini case in the
## blade's colour). The selected row is a glowing white pill with dark text. Scrolls to keep the
## selection in view.

signal selection_changed(game: Game)
signal activated(game: Game)

const ROW_H := 52.0
const PAD := 8.0       # space above the first row and below the last
const INSET := 8.0     # rows sit this far inside the frame
const BAR_PAD := 8.0   # icon inset inside a row
const ICON_W := 26.0
const ICON_GAP := 12.0
const TEXT_X := INSET + BAR_PAD + ICON_W + ICON_GAP
const FONT_SIZE := 17
const SUB_SIZE := 13

## Blade colour, used for the mini case drawn when a game has no cover yet.
var tint := Color.GRAY:
	set(v):
		tint = v
		queue_redraw()
var selected_index := 0
## First row shown at the top of the panel.
var top_row := 0

var _games: Array[Game] = []
var _font := UiStyle.font(400)
var _bold := UiStyle.font(600)
var _bar := StyleBoxFlat.new()
var _strip := StyleBoxFlat.new()
var _gloss := StyleBoxFlat.new()
var _icons := {}  # game id -> cover texture, or null when there is none
var _subs := {}   # game id -> "Developer · year", or ""


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.bg_color = Color(0.93, 0.96, 0.98)
	_bar.set_corner_radius_all(int(ROW_H / 2 - 3))
	_bar.border_color = Color(1, 1, 1)
	_bar.set_border_width_all(1)
	_bar.shadow_color = Color(1, 1, 1, 0.45)
	_bar.shadow_size = 10
	_gloss.bg_color = Color(1, 1, 1, 0.7)
	_gloss.set_corner_radius_all(int(ROW_H / 2 - 6))
	_strip.bg_color = Color(1, 1, 1, 0.05)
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


## The downloaded cover for row `i`, or null (a mini case is drawn instead). Cached.
func icon_for(i: int) -> Texture2D:
	var id := _games[i].id
	if not _icons.has(id):
		_icons[id] = Fetcher.load_cover(id)
	return _icons[id]


## Second line for row `i`: developer and year when known, else "". Cached.
func subtitle_for(i: int) -> String:
	var id := _games[i].id
	if not _subs.has(id):
		var meta := Fetcher.load_meta(id)
		var parts := PackedStringArray()
		if str(meta.get("developer", "")) != "":
			parts.append(str(meta["developer"]))
		if int(meta.get("first_release_year", 0)) > 0:
			parts.append(str(int(meta["first_release_year"])))
		_subs[id] = " · ".join(parts)
	return _subs[id]


## A cover or description arrived for game `id`: reload its icon and second line.
func refresh_icon(id: String) -> void:
	_icons.erase(id)
	_subs.erase(id)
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
	UiStyle.draw_panel(self, Rect2(Vector2.ZERO, size))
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
		var row := Rect2(Vector2(INSET, y + 3), Vector2(size.x - INSET * 2, ROW_H - 6))
		if i == selected_index:
			draw_style_box(_bar, row)
			draw_style_box(_gloss, Rect2(row.position + Vector2(6, 2), Vector2(row.size.x - 12, row.size.y * 0.42)))
			color = UiStyle.INK
		else:
			draw_style_box(_strip, row)
			if r > 0:
				draw_line(Vector2(INSET + 6, y + 1), Vector2(size.x - INSET - 6, y + 1), Color(1, 1, 1, 0.10))
		_draw_icon(i, Rect2(Vector2(INSET + BAR_PAD, y + 7), Vector2(ICON_W, ROW_H - 14)))
		if g.missing or g.hidden:
			color.a *= 0.55
		var sub := subtitle_for(i)
		var title_y := y + (ROW_H * 0.46 if sub != "" else ROW_H * 0.62)
		_text(str(g.effective("title")), Vector2(TEXT_X, title_y), color, _bold if i == selected_index else _font)
		if sub != "":
			var sc := Color(color, color.a * 0.7)
			_text(sub, Vector2(TEXT_X, y + ROW_H * 0.78), sc, _font, SUB_SIZE)
	# Small arrows when there is more above or below.
	if top_row > 0:
		_arrow(PAD * 0.5, true)
	if top_row + rows < _games.size():
		_arrow(size.y - PAD * 0.5, false)


func _draw_icon(i: int, r: Rect2) -> void:
	var tex := icon_for(i)
	if tex:
		draw_texture_rect(tex, r, false)
	else:
		# Mini case: the blade's colour with a light band across the top.
		draw_rect(r, tint.darkened(0.35))
		draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.18)), tint.lightened(0.35))
	draw_rect(r, Color(1, 1, 1, 0.55), false, 1.0)


func _text(t: String, at: Vector2, color: Color, font: Font, fs := FONT_SIZE) -> void:
	var w := size.x - at.x - INSET - BAR_PAD
	# Long titles end in an ellipsis instead of running off the panel.
	if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		while t.length() > 1 and font.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			t = t.left(-1)
		t = t.strip_edges() + "…"
	if color.v > 0.5:
		draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(1, 1, 1, 0.08))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _arrow(y: float, up: bool) -> void:
	var cx := size.x / 2.0
	var d := -4.0 if up else 4.0
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 7, y - d), Vector2(cx + 7, y - d), Vector2(cx, y + d)]), UiStyle.TEXT_DIM)
