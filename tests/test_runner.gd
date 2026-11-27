extends GutTest

var base := ""
var runner: Runner
var now := 1000


func before_each() -> void:
	base = FakeTree.temp_base("runner")
	FakeTree.remove(base)
	DirAccess.make_dir_recursive_absolute(base)
	Paths.override_dir = base + "/data"
	now = 1000
	runner = Runner.new()
	runner.sandboxed = false
	runner.clock = func() -> int: return now
	add_child_autofree(runner)


func after_each() -> void:
	FakeTree.remove(base)
	Paths.override_dir = ""


func _game(launch: String) -> Game:
	var g := Game.new()
	g.source_path = base
	g.id = Game.make_id(base + launch)
	g.title = "Test Game"
	g.launch = {"cmd": "", "args": PackedStringArray(), "cwd": base}
	g.overrides["launch"] = launch
	return g


func test_success_adds_play_time() -> void:
	var g := _game("sleep 0.3")
	watch_signals(runner)
	assert_true(runner.launch(g, Config.new()))
	assert_true(runner.is_running())
	now = 1120
	await wait_for_signal(runner.game_finished, 5)
	assert_signal_emitted(runner, "game_finished")
	assert_signal_not_emitted(runner, "game_failed")
	assert_eq(g.play_seconds, 120)
	assert_eq(g.last_played, 1120)
	assert_false(runner.is_running())


func test_quick_nonzero_exit_fails_with_tail() -> void:
	var g := _game("echo boom; exit 1")
	watch_signals(runner)
	runner.launch(g, Config.new())
	await wait_for_signal(runner.game_failed, 5)
	assert_signal_emitted(runner, "game_failed")
	var params = get_signal_parameters(runner, "game_failed")
	assert_eq(params[1], "Test Game closed with an error (code 1).")
	assert_string_contains(params[2], "boom")
	assert_eq(g.play_seconds, 0)


func test_quick_zero_exit_is_not_failure() -> void:
	var g := _game("true")
	watch_signals(runner)
	runner.launch(g, Config.new())
	await wait_for_signal(runner.game_finished, 5)
	assert_signal_emitted(runner, "game_finished")
	assert_signal_not_emitted(runner, "game_failed")


func test_slow_nonzero_exit_is_not_failure() -> void:
	var g := _game("sleep 0.3; exit 2")
	watch_signals(runner)
	runner.launch(g, Config.new())
	now = 1060
	await wait_for_signal(runner.game_finished, 5)
	assert_signal_not_emitted(runner, "game_failed")
	assert_eq(g.play_seconds, 60)


func test_build_error_fails_immediately() -> void:
	var g := Game.new()
	g.id = "x"
	g.title = "Broken"
	g.system = "ps2"
	g.source_path = base + "/nope.iso"
	watch_signals(runner)
	assert_false(runner.launch(g, Config.new()))
	assert_signal_emitted_with_parameters(runner, "game_failed", [g, "File not found: " + base + "/nope.iso", ""])


func test_second_launch_refused_while_running() -> void:
	runner.launch(_game("sleep 0.5"), Config.new())
	assert_false(runner.launch(_game("true"), Config.new()))
	await wait_for_signal(runner.game_finished, 5)


func test_missing_flatpak_message() -> void:
	FakeTree.make(base, {"Switch/Hollow Knight.nsp": "x"})
	var g: Game = RomScanner.scan(base + "/Switch")[0]
	var c := Config.new()
	c.emulators["switch"] = "sh -c 'echo error: app/dev.eden_emu.eden/x86_64/master not installed; exit 1' flatpak run dev.eden_emu.eden {path}"
	watch_signals(runner)
	runner.launch(g, c)
	await wait_for_signal(runner.game_failed, 5)
	var params = get_signal_parameters(runner, "game_failed")
	assert_eq(params[1], "dev.eden_emu.eden isn't installed. Install it with: flatpak install flathub dev.eden_emu.eden")


func test_log_is_truncated_each_launch() -> void:
	var g := _game("echo first")
	runner.launch(g, Config.new())
	await wait_for_signal(runner.game_finished, 5)
	g.overrides["launch"] = "echo second"
	runner.launch(g, Config.new())
	await wait_for_signal(runner.game_finished, 5)
	var log := FileAccess.get_file_as_string(Paths.cache_dir(g.id) + "/last-run.log")
	assert_eq(log.strip_edges(), "second")


func test_tail_returns_last_lines() -> void:
	var lines := PackedStringArray()
	for i in 30:
		lines.append("line %d" % i)
	FakeTree.make(base, {"log.txt": "\n".join(lines) + "\n"})
	var t := Runner.tail(base + "/log.txt")
	assert_eq(t.split("\n").size(), 20)
	assert_true(t.begins_with("line 10"))
	assert_true(t.ends_with("line 29"))
	assert_eq(Runner.tail(base + "/missing.txt"), "")
