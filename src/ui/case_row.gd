class_name CaseRow
extends Node3D
## A horizontal row of game cases. The selected case sits forward in the middle; neighbours step
## back and angle in toward it.

signal selection_changed(game: Game)
signal activated(game: Game)

const SPACING := 0.16
const GAP := 0.05        # extra space either side of the selected case
const BACK := 0.08       # how far neighbours sit back
const YAW := 25.0
const MOVE_TIME := 0.2

var selected_index := 0
var _cases: Array[GameCase] = []
var _tween: Tween


func show_games(games: Array[Game]) -> void:
	var keep_id := selected_game().id if selected_game() else ""
	for c in _cases:
		c.queue_free()
	_cases.clear()
	selected_index = 0
	for i in games.size():
		var c := GameCase.new()
		add_child(c)
		c.setup(games[i])
		_cases.append(c)
		if games[i].id == keep_id:
			selected_index = i
	_apply(false)


func case_count() -> int:
	return _cases.size()


func case_at(i: int) -> GameCase:
	return _cases[i]


func cases() -> Array[GameCase]:
	return _cases


func selected_game() -> Game:
	if selected_index < 0 or selected_index >= _cases.size():
		return null
	return _cases[selected_index].game


func select(index: int, animate := true) -> void:
	if _cases.is_empty():
		return
	var i := clampi(index, 0, _cases.size() - 1)
	if i == selected_index:
		return
	selected_index = i
	_apply(animate)
	selection_changed.emit(selected_game())


func activate() -> void:
	var g := selected_game()
	if g:
		activated.emit(g)


## Where case i belongs for the current selection.
func target_position(i: int) -> Vector3:
	var d := i - selected_index
	if d == 0:
		return Vector3(0, 0, BACK)
	return Vector3(d * SPACING + signf(d) * GAP, 0, 0)


func _apply(animate: bool) -> void:
	if _tween:
		_tween.kill()
		_tween = null
	if animate and is_inside_tree():
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in _cases.size():
		var c := _cases[i]
		var d := i - selected_index
		c.rest_yaw_deg = YAW if d < 0 else -YAW
		if _tween:
			_tween.tween_property(c, "position", target_position(i), MOVE_TIME)
		else:
			c.position = target_position(i)
		if not _tween:
			c.snap(d == 0)
		elif c.selected != (d == 0):
			c.selected = d == 0
		elif d != 0:
			# Still unselected but may have changed side: turn to the new resting angle.
			if _tween:
				_tween.tween_property(c, "rotation_degrees:y", c.rest_yaw_deg, MOVE_TIME)
			else:
				c.rotation_degrees.y = c.rest_yaw_deg
