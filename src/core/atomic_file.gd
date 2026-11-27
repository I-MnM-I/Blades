class_name AtomicFile
## Safe file writes: write to `path.tmp`, keep the previous file as `path.bak`, then rename.
## Loads fall back to `.bak` when the main file is unreadable; a bad main file is kept as
## `path.corrupt` so nothing is lost.


## `is_valid` (optional) checks the current file's text before it becomes the new `.bak`, so a
## bad file never replaces a good backup.
static func save_text(path: String, text: String, is_valid := Callable()) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	var err := f.get_error()
	f.close()
	var written := FileAccess.get_file_as_bytes(tmp).size() if err == OK else -1
	if err != OK or written != text.to_utf8_buffer().size():
		# Disk full or write error: leave the current file and its backup untouched.
		DirAccess.remove_absolute(tmp)
		return err if err != OK else ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(path):
		if not is_valid.is_valid() or is_valid.call(FileAccess.get_file_as_string(path)):
			DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path)


static func load_text(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return FileAccess.get_file_as_string(path)


static func save_json(path: String, data) -> Error:
	return save_text(path, JSON.stringify(data, "\t"), func(t: String) -> bool: return _parse(t) != null)


static func load_json(path: String) -> Variant:
	if FileAccess.file_exists(path):
		var parsed = _parse(FileAccess.get_file_as_string(path))
		if parsed != null:
			return parsed
		DirAccess.rename_absolute(path, path + ".corrupt")
	if FileAccess.file_exists(path + ".bak"):
		return _parse(FileAccess.get_file_as_string(path + ".bak"))
	return null


static func _parse(text: String) -> Variant:
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data
