extends GutTest

var dir := ""
var path := ""


func before_each() -> void:
	dir = ProjectSettings.globalize_path("user://test_tmp/atomic")
	DirAccess.make_dir_recursive_absolute(dir)
	path = dir + "/data.json"


func after_each() -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)


func _write_raw(p: String, text: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_save_then_load() -> void:
	assert_eq(AtomicFile.save_json(path, {"a": 1}), OK)
	assert_eq_deep(AtomicFile.load_json(path), {"a": 1.0})


func test_keeps_bak() -> void:
	AtomicFile.save_json(path, {"v": "one"})
	AtomicFile.save_json(path, {"v": "two"})
	assert_true(FileAccess.file_exists(path + ".bak"))
	assert_eq_deep(JSON.parse_string(FileAccess.get_file_as_string(path + ".bak")), {"v": "one"})
	assert_false(FileAccess.file_exists(path + ".tmp"))


func test_corrupt_main_falls_back_to_bak_and_renames() -> void:
	_write_raw(path, "{bad")
	_write_raw(path + ".bak", "{\"ok\": true}")
	assert_eq_deep(AtomicFile.load_json(path), {"ok": true})
	assert_true(FileAccess.file_exists(path + ".corrupt"))
	assert_eq(FileAccess.get_file_as_string(path + ".corrupt"), "{bad")


func test_both_bad_returns_null() -> void:
	_write_raw(path, "{bad")
	_write_raw(path + ".bak", "also bad")
	assert_null(AtomicFile.load_json(path))


func test_missing_returns_null() -> void:
	assert_null(AtomicFile.load_json(path))


func test_text_save_load() -> void:
	assert_eq(AtomicFile.save_text(path, "hello"), OK)
	assert_eq(AtomicFile.load_text(path), "hello")


func test_paths_expand_and_override() -> void:
	assert_eq(Paths.expand("~/x"), OS.get_environment("HOME") + "/x")
	assert_eq(Paths.expand("/abs"), "/abs")
	Paths.override_dir = dir
	assert_eq(Paths.data_dir(), dir)
	assert_eq(Paths.cache_dir("abc"), dir + "/cache/abc")
	Paths.override_dir = ""


func test_bad_main_file_never_replaces_good_backup() -> void:
	_write_raw(path, "{bad")
	_write_raw(path + ".bak", "{\"good\": 1}")
	AtomicFile.save_json(path, {"new": 2})
	assert_eq_deep(JSON.parse_string(FileAccess.get_file_as_string(path + ".bak")), {"good": 1.0})
	assert_eq_deep(AtomicFile.load_json(path), {"new": 2.0})
