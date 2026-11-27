class_name FixMatch
extends Modal
## Search IGDB by any text and pick the right game for the cover and description.

signal picked(game: Game, igdb_id: int)

var client: IgdbClient
var game: Game

var _query := LineEdit.new()
var _results := ItemList.new()
var _status := Label.new()
var _rows: Array = []


static func rows_from(results: Array) -> Array:
	var rows := []
	for r in results:
		if typeof(r) != TYPE_DICTIONARY:
			continue
		var m := IgdbParse.to_meta(r)
		var label: String = m["name"]
		if m["first_release_year"] > 0:
			label += " (%d)" % m["first_release_year"]
		rows.append({"label": label, "igdb_id": m["igdb_id"], "cover_image_id": m["cover_image_id"]})
	return rows


func _init() -> void:
	super()
	panel_width = 640.0
	heading("Fix match")
	_query.custom_minimum_size.y = 38
	_query.text_submitted.connect(func(_t): _search())
	box.add_child(_query)
	button("Search", _search)
	_status.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	box.add_child(_status)
	_results.custom_minimum_size = Vector2(0, 300)
	_results.fixed_icon_size = Vector2i(45, 60)
	_results.item_activated.connect(_on_pick)
	box.add_child(_results)
	button("Cancel", close)


func open_for(g: Game) -> void:
	game = g
	_query.text = str(g.effective("title"))
	_results.clear()
	_status.text = "" if client and client.has_credentials() else "Add your IGDB keys in System first."
	open()


func _search() -> void:
	if client == null or not client.has_credentials():
		return
	_status.text = "Searching…"
	_results.clear()
	var results = await client.search(_query.text, 0)
	if results == null:
		_status.text = "Couldn't reach IGDB."
		return
	_rows = rows_from(results)
	_status.text = "No results." if _rows.is_empty() else "Pick the right game (A / double-click)."
	for i in _rows.size():
		_results.add_item(_rows[i]["label"])
	if not _rows.is_empty():
		_results.select(0)
		_results.grab_focus()
	for i in _rows.size():
		var id: String = _rows[i]["cover_image_id"]
		if id == "":
			continue
		var bytes := await client.download(IgdbParse.cover_url(id, "t_cover_small"))
		var img := Image.new()
		if bytes.size() > 3 and bytes[0] == 0xFF and img.load_jpg_from_buffer(bytes) == OK and i < _results.item_count:
			_results.set_item_icon(i, ImageTexture.create_from_image(img))


func _on_pick(index: int) -> void:
	if index < 0 or index >= _rows.size():
		return
	close()
	picked.emit(game, int(_rows[index]["igdb_id"]))
