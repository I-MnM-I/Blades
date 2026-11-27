extends SceneTree
## Live check against IGDB with the keys in your local config.toml (never committed).
## Run: flatpak run org.godotengine.Godot --headless --path . -s res://tests/live/igdb_smoke.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var config := Config.load_from(Paths.config_path())
	var client := IgdbClient.new()
	client.config = config
	root.add_child(client)
	if not client.has_credentials():
		print("No IGDB keys in config.toml; add them in the System blade first.")
		quit(1)
		return
	var ids := IgdbParse.PLATFORM_IDS.values()
	var unique := {}
	for i in ids:
		unique[i] = true
	var r = await client._query("fields id,name; where id = (%s); limit 50;" % ",".join(unique.keys().map(func(i): return str(i))))
	if r == null:
		print("IGDB request failed (check the keys).")
		quit(1)
		return
	var names := {}
	for p in r:
		names[int(p["id"])] = p["name"]
	for key in IgdbParse.PLATFORM_IDS:
		print("%-10s -> %3d %s" % [key, IgdbParse.PLATFORM_IDS[key], names.get(IgdbParse.PLATFORM_IDS[key], "??? NOT FOUND")])
	var hits = await client.search("Grand Theft Auto V", 12)
	print("GTA V on Xbox 360: ", IgdbParse.pick_best(hits, "Grand Theft Auto V").get("name", "no match"))
	quit(0)
