class_name FakeTree
## Builds throwaway folder trees for scanner tests. Keys are relative paths; values are file
## contents. A key ending in "/" makes an empty folder.


static func make(base: String, spec: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(base)
	for rel in spec:
		var p: String = base + "/" + rel
		if rel.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(p)
			continue
		DirAccess.make_dir_recursive_absolute(p.get_base_dir())
		var f := FileAccess.open(p, FileAccess.WRITE)
		f.store_string(str(spec[rel]))
		f.close()


static func remove(base: String) -> void:
	if not DirAccess.dir_exists_absolute(base):
		return
	for d in DirAccess.get_directories_at(base):
		remove(base + "/" + d)
	for f in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base + "/" + f)
	DirAccess.remove_absolute(base)


static func temp_base(name: String) -> String:
	return ProjectSettings.globalize_path("user://test_tmp/" + name)
