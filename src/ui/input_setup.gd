class_name InputSetup
## Registers Blades' input actions (controller, keyboard) at startup. Mouse is handled by the
## controls themselves.

const ACTIONS := {
	"blade_prev": {"keys": [KEY_Q], "buttons": [JOY_BUTTON_LEFT_SHOULDER]},
	"blade_next": {"keys": [KEY_E], "buttons": [JOY_BUTTON_RIGHT_SHOULDER]},
	"move_left": {"keys": [KEY_LEFT], "buttons": [JOY_BUTTON_DPAD_LEFT], "axis": [JOY_AXIS_LEFT_X, -1.0]},
	"move_right": {"keys": [KEY_RIGHT], "buttons": [JOY_BUTTON_DPAD_RIGHT], "axis": [JOY_AXIS_LEFT_X, 1.0]},
	"move_up": {"keys": [KEY_UP], "buttons": [JOY_BUTTON_DPAD_UP], "axis": [JOY_AXIS_LEFT_Y, -1.0]},
	"move_down": {"keys": [KEY_DOWN], "buttons": [JOY_BUTTON_DPAD_DOWN], "axis": [JOY_AXIS_LEFT_Y, 1.0]},
	"play": {"keys": [KEY_ENTER, KEY_KP_ENTER], "buttons": [JOY_BUTTON_A]},
	"back": {"keys": [KEY_ESCAPE], "buttons": [JOY_BUTTON_B]},
	"options": {"keys": [KEY_TAB], "buttons": [JOY_BUTTON_X]},
	"scroll_up": {"keys": [KEY_PAGEUP], "buttons": [], "axis": [JOY_AXIS_RIGHT_Y, -1.0]},
	"scroll_down": {"keys": [KEY_PAGEDOWN], "buttons": [], "axis": [JOY_AXIS_RIGHT_Y, 1.0]},
	"toggle_fullscreen": {"keys": [KEY_F11], "buttons": [JOY_BUTTON_START]},
}


static func ensure_actions() -> void:
	for name in ACTIONS:
		if InputMap.has_action(name):
			continue
		var spec: Dictionary = ACTIONS[name]
		InputMap.add_action(name, 0.5)
		for k in spec["keys"]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(name, ev)
		for b in spec["buttons"]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = b
			InputMap.action_add_event(name, jb)
		if spec.has("axis"):
			var ja := InputEventJoypadMotion.new()
			ja.axis = spec["axis"][0]
			ja.axis_value = spec["axis"][1]
			InputMap.action_add_event(name, ja)
	# Let controller A/B and the stick drive menus and popups too.
	_add_joy("ui_accept", JOY_BUTTON_A)
	_add_joy("ui_cancel", JOY_BUTTON_B)


static func _add_joy(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		return
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and ev.button_index == button:
			return
	var jb := InputEventJoypadButton.new()
	jb.button_index = button
	InputMap.action_add_event(action, jb)
