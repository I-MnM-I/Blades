class_name OptionsMenu
extends Modal
## Per-game options: Fix match, Edit details, Hide/Unhide, Remove (missing games only).

signal fix_match_requested(game: Game)
## Emitted after any change that should be saved and redrawn.
signal changed(game: Game)
signal removed(game: Game)

const PLATFORMS := [
	Game.PLATFORM_360, Game.PLATFORM_PS3, Game.PLATFORM_SWITCH,
	Game.PLATFORM_PC, Game.PLATFORM_RETRO, Game.PLATFORM_UNKNOWN,
]

var game: Game


static func items_for(g: Game) -> PackedStringArray:
	var items := PackedStringArray(["Fix match", "Edit details", "Unhide" if g.hidden else "Hide"])
	if g.missing:
		items.append("Remove")
	return items


## Stores only the fields that differ from the scanned values as overrides.
static func apply_edit(g: Game, title: String, platform: String, launch: String) -> void:
	_set_override(g, "title", title.strip_edges(), g.title)
	_set_override(g, "platform", platform, g.platform)
	var l := launch.strip_edges()
	if l == "":
		g.overrides.erase("launch")
	else:
		g.overrides["launch"] = l


static func toggle_hidden(g: Game) -> void:
	g.hidden = not g.hidden


static func _set_override(g: Game, key: String, value: String, scanned: String) -> void:
	if value == "" or value == scanned:
		g.overrides.erase(key)
	else:
		g.overrides[key] = value


func open_for(g: Game) -> void:
	game = g
	clear()
	heading(str(g.effective("title")))
	for item in items_for(g):
		button(item, _on_item.bind(item))
	open()


func _on_item(item: String) -> void:
	match item:
		"Fix match":
			close()
			fix_match_requested.emit(game)
		"Edit details":
			_show_edit()
		"Hide", "Unhide":
			toggle_hidden(game)
			close()
			changed.emit(game)
		"Remove":
			close()
			removed.emit(game)


func _show_edit() -> void:
	clear()
	heading("Edit details")
	var title := LineEdit.new()
	title.text = str(game.effective("title"))
	title.placeholder_text = game.title
	_row("Title", title)
	var platform := OptionButton.new()
	for p in PLATFORMS:
		platform.add_item(p)
		if p == game.effective("platform"):
			platform.select(platform.item_count - 1)
	_row("Shown under", platform)
	var launch := LineEdit.new()
	launch.text = str(game.overrides.get("launch", ""))
	launch.placeholder_text = "Default: " + _default_launch_text()
	_row("Launch command", launch)
	button("Save", func():
		apply_edit(game, title.text, platform.get_item_text(platform.selected), launch.text)
		close()
		changed.emit(game))
	button("Cancel", close)
	_center.call_deferred()
	_focus_first.call_deferred()


func _default_launch_text() -> String:
	if game.system != "":
		return "%s emulator" % game.system
	return str(game.launch.get("cmd", "")).get_file()


func _row(label: String, field: Control) -> void:
	var l := Label.new()
	l.text = label
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	box.add_child(l)
	field.custom_minimum_size.y = 38
	box.add_child(field)
