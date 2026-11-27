class_name Fetcher
extends Node
## Fetches covers and descriptions in the background, one game at a time, into
## cache/<game id>/meta.json and cover.jpg. Never blocks the UI; failures are retried next start.

signal meta_ready(game_id: String)

var client: IgdbClient
var config: Config

var _queue: Array[Game] = []
var _forced := {}
var _running := false


func enqueue(game: Game) -> void:
	if _queued(game.id) or not needs_fetch(game):
		return
	_queue.append(game)


## Fix match: use this IGDB game for `game` and fetch again even if cached.
func refetch(game: Game, igdb_id: int) -> void:
	game.igdb_id = igdb_id
	_forced[game.id] = true
	for i in _queue.size():
		if _queue[i].id == game.id:
			_queue.remove_at(i)
			break
	_queue.push_front(game)


func pending() -> int:
	return _queue.size()


func is_running() -> bool:
	return _running


func run() -> void:
	if _running or client == null or not client.has_credentials():
		return
	_running = true
	while not _queue.is_empty():
		var game: Game = _queue.pop_front()
		await _fetch_one(game)
	_running = false


func _fetch_one(game: Game) -> void:
	var forced: bool = _forced.get(game.id, false)
	_forced.erase(game.id)
	var results
	if game.igdb_id > 0:
		results = await client.by_id(game.igdb_id)
	else:
		results = await client.search(str(game.effective("title")), IgdbParse.platform_id(game))
	if results == null:
		return  # offline or IGDB error: needs_fetch() stays true, so it is retried next start
	var best := IgdbParse.pick_best(results, str(game.effective("title")))
	if best.is_empty():
		return
	var meta := IgdbParse.to_meta(best)
	var dir := Paths.cache_dir(game.id)
	DirAccess.make_dir_recursive_absolute(dir)
	AtomicFile.save_json(dir + "/meta.json", meta)
	var cover_path := dir + "/cover.jpg"
	if forced and FileAccess.file_exists(cover_path):
		DirAccess.remove_absolute(cover_path)
	if meta["cover_image_id"] != "":
		var bytes := await client.download(IgdbParse.cover_url(meta["cover_image_id"]))
		if _is_image(bytes):
			var f := FileAccess.open(cover_path, FileAccess.WRITE)
			if f:
				f.store_buffer(bytes)
				f.close()
	meta_ready.emit(game.id)


func _queued(id: String) -> bool:
	for g in _queue:
		if g.id == id:
			return true
	return false


static func _is_image(bytes: PackedByteArray) -> bool:
	if bytes.size() < 8:
		return false
	var img := Image.new()
	# Check the signature first so error pages aren't handed to the decoders.
	if bytes[0] == 0xFF and bytes[1] == 0xD8 and bytes[2] == 0xFF:
		return img.load_jpg_from_buffer(bytes) == OK
	if bytes[0] == 0x89 and bytes[1] == 0x50 and bytes[2] == 0x4E and bytes[3] == 0x47:
		return img.load_png_from_buffer(bytes) == OK
	return false


static func needs_fetch(game: Game) -> bool:
	var dir := Paths.cache_dir(game.id)
	if not FileAccess.file_exists(dir + "/meta.json"):
		return true
	var meta := load_meta(game.id)
	return str(meta.get("cover_image_id", "")) != "" and not FileAccess.file_exists(dir + "/cover.jpg")


static func load_meta(game_id: String) -> Dictionary:
	var d = AtomicFile.load_json(Paths.cache_dir(game_id) + "/meta.json")
	return d if typeof(d) == TYPE_DICTIONARY else {}


static func load_cover(game_id: String) -> Texture2D:
	var path := Paths.cache_dir(game_id) + "/cover.jpg"
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	return ImageTexture.create_from_image(img) if img else null
