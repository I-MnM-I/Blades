extends GutTest

var base := ""
var client: IgdbClient
var fetcher: Fetcher
var config: Config
var calls := []
var games_replies := []
var cover_body := PackedByteArray()


func before_each() -> void:
	base = FakeTree.temp_base("fetcher")
	FakeTree.remove(base)
	Paths.override_dir = base
	calls = []
	games_replies = []
	cover_body = _tiny_jpeg()
	config = Config.new()
	config.igdb_client_id = "cid"
	config.igdb_client_secret = "csecret"
	client = IgdbClient.new()
	client.config = config
	client.transport = _fake
	client.min_interval_ms = 0
	add_child_autofree(client)
	fetcher = Fetcher.new()
	fetcher.client = client
	fetcher.config = config
	add_child_autofree(fetcher)


func after_each() -> void:
	FakeTree.remove(base)
	Paths.override_dir = ""


func _tiny_jpeg() -> PackedByteArray:
	var img := Image.create(4, 6, false, Image.FORMAT_RGB8)
	img.fill(Color.RED)
	return img.save_jpg_to_buffer()


func _fixture() -> String:
	return FileAccess.get_file_as_string("res://tests/fixtures/igdb/search_lego_batman2.json")


func _fake(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	calls.append({"url": url, "headers": headers, "body": body})
	if url.begins_with("https://id.twitch.tv/oauth2/token"):
		return {"code": 200, "body": JSON.stringify({"access_token": "tok%d" % calls.size(), "expires_in": 5000}).to_utf8_buffer()}
	if url == "https://api.igdb.com/v4/games":
		var reply: Dictionary = games_replies.pop_front() if not games_replies.is_empty() else {"code": 200, "body": _fixture()}
		return {"code": reply["code"], "body": str(reply["body"]).to_utf8_buffer()}
	if url.begins_with("https://images.igdb.com/"):
		return {"code": 200, "body": cover_body}
	return {"code": 404, "body": PackedByteArray()}


func _game() -> Game:
	var g := Game.new()
	g.id = "lb2"
	g.title = "LEGO Batman 2 - DC Super Heroes"
	g.platform = Game.PLATFORM_360
	return g


func _urls() -> Array:
	return calls.map(func(c): return c["url"])


func test_fetch_writes_meta_and_cover() -> void:
	watch_signals(fetcher)
	fetcher.enqueue(_game())
	await fetcher.run()
	var meta := Fetcher.load_meta("lb2")
	assert_eq(meta["igdb_id"], 900)
	assert_eq(meta["summary"], "Sample summary written for tests.")
	assert_true(FileAccess.file_exists(Paths.cache_dir("lb2") + "/cover.jpg"))
	assert_not_null(Fetcher.load_cover("lb2"))
	assert_signal_emitted_with_parameters(fetcher, "meta_ready", ["lb2"])
	assert_has(_urls(), "https://images.igdb.com/igdb/image/upload/t_cover_big_2x/co1abc.jpg")


func test_request_headers_and_body() -> void:
	fetcher.enqueue(_game())
	await fetcher.run()
	var games_call: Dictionary = calls.filter(func(c): return c["url"] == "https://api.igdb.com/v4/games")[0]
	assert_has(games_call["headers"], "Client-ID: cid")
	assert_has(games_call["headers"], "Authorization: Bearer tok1")
	assert_string_contains(games_call["body"], "where platforms = (12);")
	var token_call: Dictionary = calls[0]
	assert_false("csecret" in token_call["url"], "secret must not be in the URL")
	assert_string_contains(token_call["body"], "client_secret=csecret")


func test_rejects_non_image_cover() -> void:
	cover_body = "<html>error</html>".to_utf8_buffer()
	fetcher.enqueue(_game())
	await fetcher.run()
	assert_eq(Fetcher.load_meta("lb2")["igdb_id"], 900)
	assert_false(FileAccess.file_exists(Paths.cache_dir("lb2") + "/cover.jpg"))
	assert_null(Fetcher.load_cover("lb2"))
	assert_true(Fetcher.needs_fetch(_game()), "retried next start")


func test_refreshes_token_on_401() -> void:
	games_replies = [{"code": 401, "body": "{}"}]
	var results = await client.search("LEGO Batman 2", 12)
	assert_eq(results.size(), 2)
	var token_calls := _urls().filter(func(u): return u.begins_with("https://id.twitch.tv"))
	assert_eq(token_calls.size(), 2)


func test_token_reused_between_requests() -> void:
	await client.search("A", 12)
	await client.search("B", 12)
	assert_eq(_urls().filter(func(u): return u.begins_with("https://id.twitch.tv")).size(), 1)


func test_no_credentials_does_nothing() -> void:
	config.igdb_client_id = ""
	fetcher.enqueue(_game())
	await fetcher.run()
	assert_eq(calls.size(), 0)
	assert_eq(fetcher.pending(), 1)


func test_no_match_saves_nothing_and_continues() -> void:
	games_replies = [{"code": 200, "body": "[]"}]
	var other := _game()
	other.id = "other"
	fetcher.enqueue(_game())
	fetcher.enqueue(other)
	await fetcher.run()
	assert_eq_deep(Fetcher.load_meta("lb2"), {})
	assert_eq(Fetcher.load_meta("other")["igdb_id"], 900)


func test_network_error_keeps_game_for_later() -> void:
	client.transport = func(_m, _u, _h, _b): return {"code": 0, "body": PackedByteArray()}
	fetcher.enqueue(_game())
	await fetcher.run()
	assert_eq_deep(Fetcher.load_meta("lb2"), {})
	assert_true(Fetcher.needs_fetch(_game()))


func test_skips_cached() -> void:
	fetcher.enqueue(_game())
	await fetcher.run()
	calls = []
	fetcher.enqueue(_game())
	await fetcher.run()
	assert_eq(calls.size(), 0)


func test_refetch_uses_id_and_overwrites() -> void:
	fetcher.enqueue(_game())
	await fetcher.run()
	calls = []
	var g := _game()
	fetcher.refetch(g, 900)
	await fetcher.run()
	assert_eq(g.igdb_id, 900)
	var games_call: Dictionary = calls.filter(func(c): return c["url"] == "https://api.igdb.com/v4/games")[0]
	assert_string_contains(games_call["body"], "where id = 900;")


func test_saved_igdb_id_used_for_lookup() -> void:
	var g := _game()
	g.igdb_id = 900
	fetcher.enqueue(g)
	await fetcher.run()
	var body: String = calls.filter(func(c): return c["url"] == "https://api.igdb.com/v4/games")[0]["body"]
	assert_string_contains(body, "where id = 900;")


func test_rate_limiter_spacing() -> void:
	var rl := RateLimiter.new(4, 1000)
	var t := 0
	for i in 10:
		t += rl.wait_ms(t)
		rl.record(t)
	assert_gte(t, 2000)
	assert_lt(t, 2600)
