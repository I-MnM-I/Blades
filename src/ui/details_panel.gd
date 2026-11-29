class_name DetailsPanel
extends VBoxContainer
## Title, year and developer, description and play history for the selected game.

## Current unix time; replaced in tests.
var now: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _title := Label.new()
var _subtitle := Label.new()
var _summary := RichTextLabel.new()
var _stats := Label.new()


static func format_play_time(seconds: int) -> String:
	if seconds <= 0:
		return "Never played"
	if seconds < 60:
		return "Played under a minute"
	var h := seconds / 3600
	var m := (seconds % 3600) / 60
	if h == 0:
		return "Played %d m" % m
	if m == 0:
		return "Played %d h" % h
	return "Played %d h %d m" % [h, m]


static func format_ago(unix: int, now_unix: int) -> String:
	var days := (now_unix - unix) / 86400
	if days <= 0:
		return "today"
	if days == 1:
		return "yesterday"
	if days < 30:
		return "%d days ago" % days
	return Time.get_date_string_from_unix_time(unix)


func _init() -> void:
	add_theme_constant_override("separation", int(UiStyle.STEP))
	for l in [_title, _subtitle, _stats]:
		l.add_theme_font_override("font", UiStyle.font(400))
		l.add_theme_color_override("font_color", UiStyle.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_font_override("font", UiStyle.font(600))
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.2))
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 0)
	_title.add_theme_constant_override("shadow_outline_size", 6)
	_subtitle.add_theme_font_size_override("font_size", 15)
	_subtitle.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	_stats.add_theme_font_size_override("font_size", 14)
	_stats.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	_summary.add_theme_font_override("normal_font", UiStyle.font(400))
	_summary.add_theme_font_size_override("normal_font_size", 15)
	_summary.add_theme_constant_override("line_separation", 3)
	_summary.add_theme_color_override("default_color", Color(1, 1, 1, 0.82))
	_summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_summary.scroll_active = true
	_summary.fit_content = false
	_summary.selection_enabled = false
	add_child(_title)
	add_child(_subtitle)
	add_child(_summary)
	add_child(_stats)


func show_game(game: Game, meta: Dictionary) -> void:
	if game == null:
		_title.text = ""
		_subtitle.text = ""
		_summary.text = ""
		_stats.text = ""
		return
	var name := str(meta.get("name", ""))
	_title.text = str(game.overrides["title"]) if game.overrides.has("title") else (name if name != "" else game.title)
	var parts := PackedStringArray()
	if int(meta.get("first_release_year", 0)) > 0:
		parts.append(str(int(meta["first_release_year"])))
	if str(meta.get("developer", "")) != "":
		parts.append(str(meta["developer"]))
	_subtitle.text = " · ".join(parts)
	_subtitle.visible = not parts.is_empty()
	var summary := str(meta.get("summary", ""))
	_summary.text = summary
	_summary.scroll_to_line(0)
	if game.missing:
		_stats.text = "Files not found"
	elif game.play_seconds > 0 and game.last_played > 0:
		_stats.text = "%s · Last played %s" % [format_play_time(game.play_seconds), format_ago(game.last_played, now.call())]
	elif game.play_seconds > 0:
		_stats.text = format_play_time(game.play_seconds)
	else:
		_stats.text = ""
	_stats.visible = _stats.text != ""
	modulate.a = 0.6 if game.missing else 1.0


func scroll(lines: int) -> void:
	var bar := _summary.get_v_scroll_bar()
	bar.value += lines * 24


func title_text() -> String:
	return _title.text


func subtitle_text() -> String:
	return _subtitle.text


func summary_text() -> String:
	return _summary.text


func stats_text() -> String:
	return _stats.text
