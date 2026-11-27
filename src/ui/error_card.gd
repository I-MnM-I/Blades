class_name ErrorCard
extends Modal
## A short error message, with the last lines of the game's output when there are any.

var _title := Label.new()
var _message := Label.new()
var _log := TextEdit.new()


func _init() -> void:
	super()
	panel_width = 680.0
	_title.add_theme_font_size_override("font_size", 26)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.editable = false
	_log.custom_minimum_size = Vector2(0, 240)
	_log.add_theme_font_override("font", SystemFont.new())
	_log.add_theme_font_size_override("font_size", 14)
	box.add_child(_title)
	box.add_child(_message)
	box.add_child(_log)
	button("OK", close)


func show_error(title: String, message: String, log_tail: String) -> void:
	_title.text = title
	_message.text = message
	_log.text = log_tail
	_log.visible = log_tail != ""
	open()


func title_text() -> String:
	return _title.text


func message_text() -> String:
	return _message.text


func log_text() -> String:
	return _log.text


func log_visible() -> bool:
	return _log.visible
