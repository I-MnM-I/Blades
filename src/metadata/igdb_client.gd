class_name IgdbClient
extends Node
## Talks to the IGDB API v4 with the user's Twitch client credentials. The network call is a
## replaceable `transport` so tests never touch the internet.

const TOKEN_URL := "https://id.twitch.tv/oauth2/token"
const GAMES_URL := "https://api.igdb.com/v4/games"

var config: Config
## func(method: int, url: String, headers: PackedStringArray, body: String) -> {"code": int, "body": PackedByteArray}
## (may be a coroutine). code 0 means the request never got an answer.
var transport: Callable = _http
var min_interval_ms := 1  # 0 disables rate limiting (tests)

var _token := ""
var _token_expires_ms := 0
var _limiter := RateLimiter.new(4, 1000)


func has_credentials() -> bool:
	return config != null and config.igdb_client_id != "" and config.igdb_client_secret != ""


## Search results (Array of dictionaries), or null when IGDB couldn't be reached.
func search(text: String, platform_id: int) -> Variant:
	return await _query(IgdbParse.search_query(text, platform_id))


func by_id(igdb_id: int) -> Variant:
	return await _query(IgdbParse.id_query(igdb_id))


## Raw bytes, or empty on any failure.
func download(url: String) -> PackedByteArray:
	await _throttle()
	var r: Dictionary = await transport.call(HTTPClient.METHOD_GET, url, PackedStringArray(), "")
	return r["body"] if r["code"] == 200 else PackedByteArray()


func _query(body: String) -> Variant:
	for attempt in 2:
		if not await _ensure_token():
			return null
		await _throttle()
		var headers := PackedStringArray([
			"Client-ID: " + config.igdb_client_id,
			"Authorization: Bearer " + _token,
			"Accept: application/json",
		])
		var r: Dictionary = await transport.call(HTTPClient.METHOD_POST, GAMES_URL, headers, body)
		if r["code"] == 401 and attempt == 0:
			_token = ""
			continue
		if r["code"] != 200:
			return null
		var parsed = JSON.parse_string(PackedByteArray(r["body"]).get_string_from_utf8())
		return parsed if typeof(parsed) == TYPE_ARRAY else null
	return null


func _ensure_token() -> bool:
	if not has_credentials():
		return false
	if _token != "" and Time.get_ticks_msec() < _token_expires_ms:
		return true
	var body := "client_id=%s&client_secret=%s&grant_type=client_credentials" % [
		config.igdb_client_id.uri_encode(), config.igdb_client_secret.uri_encode()]
	var headers := PackedStringArray(["Content-Type: application/x-www-form-urlencoded"])
	var r: Dictionary = await transport.call(HTTPClient.METHOD_POST, TOKEN_URL, headers, body)
	if r["code"] != 200:
		return false
	var d = JSON.parse_string(PackedByteArray(r["body"]).get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY or not d.has("access_token"):
		return false
	_token = str(d["access_token"])
	# Refresh a minute early.
	_token_expires_ms = Time.get_ticks_msec() + max(0, int(d.get("expires_in", 0)) - 60) * 1000
	return true


func _throttle() -> void:
	if min_interval_ms <= 0:
		return
	var wait := _limiter.wait_ms(Time.get_ticks_msec())
	if wait > 0:
		await get_tree().create_timer(wait / 1000.0).timeout
	_limiter.record(Time.get_ticks_msec())


func _http(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 20.0
	add_child(req)
	var err := req.request(url, headers, method, body)
	if err != OK:
		req.queue_free()
		return {"code": 0, "body": PackedByteArray()}
	var res: Array = await req.request_completed
	req.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS:
		return {"code": 0, "body": PackedByteArray()}
	return {"code": res[1], "body": res[3]}
