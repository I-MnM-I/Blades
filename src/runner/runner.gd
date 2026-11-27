class_name Runner
extends Node
## Starts one game at a time, watches its process, records play time and reports failures.

signal game_started(game: Game)
signal game_finished(game: Game, seconds: int)
signal game_failed(game: Game, message: String, log_tail: String)

## An exit within this many seconds with a non-zero code counts as "failed to start".
const QUICK_EXIT_SECONDS := 5
const POLL_SECONDS := 0.5

var sandboxed := LaunchCommand.is_sandboxed()
## Returns the current unix time in seconds; replaced in tests.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _pid := -1
var _game: Game
var _started := 0
var _command := ""
var _log := ""
var _since_poll := 0.0


func launch(game: Game, config: Config) -> bool:
	if is_running():
		return false
	var built := LaunchCommand.build(game, config, sandboxed)
	if not built["ok"]:
		game_failed.emit(game, built["error"], "")
		return false
	var dir := Paths.cache_dir(game.id)
	DirAccess.make_dir_recursive_absolute(dir)
	_log = dir + "/last-run.log"
	var f := FileAccess.open(_log, FileAccess.WRITE)
	if f:
		f.close()
	_command = built["args"][built["args"].size() - 1]
	_pid = OS.create_process(built["program"], built["args"])
	if _pid == -1:
		game_failed.emit(game, "Couldn't start %s." % built["program"], "")
		return false
	_game = game
	_started = clock.call()
	_since_poll = 0.0
	game_started.emit(game)
	return true


func is_running() -> bool:
	return _pid != -1


func _process(delta: float) -> void:
	if _pid == -1:
		return
	_since_poll += delta
	if _since_poll < POLL_SECONDS:
		return
	_since_poll = 0.0
	if OS.is_process_running(_pid):
		return
	var code := OS.get_process_exit_code(_pid)
	var game := _game
	var seconds: int = max(0, clock.call() - _started)
	_pid = -1
	_game = null
	if seconds < QUICK_EXIT_SECONDS and code != 0:
		game_failed.emit(game, _failure_message(game, code), tail(_log))
		return
	game.play_seconds += seconds
	game.last_played = clock.call()
	game_finished.emit(game, seconds)


func _failure_message(game: Game, code: int) -> String:
	var log := FileAccess.get_file_as_string(_log) if FileAccess.file_exists(_log) else ""
	if "not installed" in log:
		var m := RegEx.create_from_string("flatpak run ([A-Za-z0-9_.-]+\\.[A-Za-z0-9_-]+)").search(_command)
		if m:
			var app := m.get_string(1)
			return "%s isn't installed. Install it with: flatpak install flathub %s" % [app, app]
	return "%s closed with an error (code %d)." % [str(game.effective("title")), code]


static func tail(path: String, lines: int = 20) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var all := FileAccess.get_file_as_string(path).strip_edges(false, true).split("\n")
	return "\n".join(all.slice(max(0, all.size() - lines)))
