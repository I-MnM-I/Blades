class_name SystemBlade
extends ScrollContainer
## Settings: rescan, IGDB keys, scan folders, emulators, display and sound. Every change is
## saved to config.toml straight away.

signal settings_changed

const IGDB_HELP_URL := "https://api-docs.igdb.com/#getting-started"
const EDITABLE_SYSTEMS := ["wii", "gamecube", "psp", "ds", "ps2", "ps1", "snes", "gba", "gb", "gbc", "n64", "nes", "genesis"]

var config: Config
## Returns how many games the library has after rescanning.
var _rescan: Callable

var _box := VBoxContainer.new()
var _status := Label.new()
var _id := LineEdit.new()
var _secret := LineEdit.new()
var _roots_box := {"games": VBoxContainer.new(), "roms": VBoxContainer.new()}
var _dialog: FileDialog
var _dialog_kind := "games"


func _init() -> void:
	_id.placeholder_text = "Client ID"
	_secret.placeholder_text = "Client secret"
	_secret.secret = true


func setup(cfg: Config, rescan_fn: Callable) -> void:
	config = cfg
	_rescan = rescan_fn


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	theme = UiStyle.make_theme(18)
	# No left indent: settings line up with the blade's heading. Room on the right for the scrollbar.
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 0)
	margin.add_theme_constant_override("margin_right", int(UiStyle.STEP * 3))
	margin.add_theme_constant_override("margin_top", int(UiStyle.STEP))
	margin.add_theme_constant_override("margin_bottom", int(UiStyle.STEP * 3))
	add_child(margin)
	_box.add_theme_constant_override("separation", int(UiStyle.STEP))
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(_box)
	_build()


# --- settings (used by the controls and by tests) ---

func set_fullscreen(v: bool) -> void:
	config.fullscreen = v
	_save()


func set_on_launch(v: String) -> void:
	config.on_launch = v
	_save()


func set_show_hidden(v: bool) -> void:
	config.show_hidden = v
	_save()


func set_volume(v: float) -> void:
	config.volume = clampf(v, 0.0, 1.0)
	_save()


func set_igdb(id: String, secret: String) -> void:
	if id.strip_edges() == config.igdb_client_id and secret.strip_edges() == config.igdb_client_secret:
		return  # moving focus through the fields must not rewrite the file
	config.igdb_client_id = id.strip_edges()
	config.igdb_client_secret = secret.strip_edges()
	_save()


func switch_emulator() -> String:
	return "Ryujinx" if "Ryujinx" in str(config.emulators.get("switch", "")) else "Eden"


func set_switch_emulator(name: String) -> void:
	if name == switch_emulator():
		return
	var a = config.emulators.get("switch", "")
	config.emulators["switch"] = config.emulators.get("switch_alt", "")
	config.emulators["switch_alt"] = a
	_save()


func set_emulator(system: String, command: String) -> void:
	if str(config.emulators.get(system, "")) == command.strip_edges():
		return
	config.emulators[system] = command.strip_edges()
	_save()


func add_root(kind: String, path: String) -> void:
	var p := _tilde(path.trim_suffix("/"))
	var roots := _roots(kind)
	if p == "" or p in roots:
		return
	roots.append(p)
	_set_roots(kind, roots)
	_save()
	_fill_roots(kind)


func remove_root(kind: String, path: String) -> void:
	var roots := _roots(kind)
	var i := roots.find(path)
	if i == -1:
		return
	roots.remove_at(i)
	_set_roots(kind, roots)
	_save()
	_fill_roots(kind)


func rescan() -> void:
	_status.visible = true
	_status.text = "Scanning…"
	var n: int = _rescan.call()
	_status.text = "Found %d game%s" % [n, "" if n == 1 else "s"]


func status_text() -> String:
	return _status.text


func id_field() -> LineEdit:
	return _id


func secret_field() -> LineEdit:
	return _secret


func focus_first() -> void:
	for c in _box.get_children():
		if c is Control and c.focus_mode != Control.FOCUS_NONE:
			c.grab_focus()
			return


# --- helpers ---

func _save() -> void:
	config.save_to(Paths.config_path())
	settings_changed.emit()


func _roots(kind: String) -> PackedStringArray:
	return config.game_roots if kind == "games" else config.rom_roots


func _set_roots(kind: String, roots: PackedStringArray) -> void:
	if kind == "games":
		config.game_roots = roots
	else:
		config.rom_roots = roots


static func _tilde(p: String) -> String:
	var home := OS.get_environment("HOME")
	for prefix in [home, "/var" + home]:
		if prefix != "" and (p == prefix or p.begins_with(prefix + "/")):
			return "~" + p.substr(prefix.length())
	return p


# --- UI ---

func _build() -> void:
	_button("Rescan for games", rescan)
	_status.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	_status.visible = false  # shown once there is something to say
	_box.add_child(_status)

	_heading("Covers and descriptions (IGDB)")
	_note("Free keys from a Twitch developer app. They stay on this computer.")
	_id.text = config.igdb_client_id
	_secret.text = config.igdb_client_secret
	for f in [_id, _secret]:
		f.custom_minimum_size.y = 40
		f.text_submitted.connect(func(_t): set_igdb(_id.text, _secret.text))
		f.focus_exited.connect(func(): set_igdb(_id.text, _secret.text))
		_box.add_child(f)
	_button("How to get keys", func(): OS.shell_open(IGDB_HELP_URL))

	_heading("Game folders")
	_note("Each subfolder with a play.sh, run.sh, run-*.sh or recomp.toml is a game.")
	_box.add_child(_roots_box["games"])
	_fill_roots("games")
	_button("Add game folder…", func(): _pick_folder("games"))

	_heading("ROM folders")
	_box.add_child(_roots_box["roms"])
	_fill_roots("roms")
	_button("Add ROM folder…", func(): _pick_folder("roms"))

	_heading("Emulators")
	var sw := OptionButton.new()
	sw.add_item("Eden")
	sw.add_item("Ryujinx")
	sw.select(1 if switch_emulator() == "Ryujinx" else 0)
	sw.item_selected.connect(func(i): set_switch_emulator(sw.get_item_text(i)))
	_labeled("Switch", sw)
	for system in EDITABLE_SYSTEMS:
		var e := LineEdit.new()
		e.text = str(config.emulators.get(system, ""))
		e.placeholder_text = "Not set: e.g. flatpak run <app id> {path}"
		e.text_submitted.connect(func(t): set_emulator(system, t))
		e.focus_exited.connect(func(): set_emulator(system, e.text))
		_labeled(system.to_upper(), e)

	_heading("Display and sound")
	var fs := CheckButton.new()
	fs.text = "Start fullscreen"
	fs.button_pressed = config.fullscreen
	fs.toggled.connect(set_fullscreen)
	_box.add_child(fs)
	var hide := CheckButton.new()
	hide.text = "Hide Blades while a game runs"
	hide.button_pressed = config.on_launch == "hide"
	hide.toggled.connect(func(on): set_on_launch("hide" if on else "stay"))
	_box.add_child(hide)
	var hidden := CheckButton.new()
	hidden.text = "Show hidden games"
	hidden.button_pressed = config.show_hidden
	hidden.toggled.connect(set_show_hidden)
	_box.add_child(hidden)
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = config.volume
	vol.drag_ended.connect(func(_c): set_volume(vol.value))
	_labeled("Volume", vol)

	_note("Blades is an unofficial fan project, not affiliated with or endorsed by Microsoft. Game data from IGDB.")


func _fill_roots(kind: String) -> void:
	var box: VBoxContainer = _roots_box[kind]
	if not is_inside_tree():
		return
	for c in box.get_children():
		c.queue_free()
	for r in _roots(kind):
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = r
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		row.add_child(l)
		var b := Button.new()
		b.text = "Remove"
		b.pressed.connect(remove_root.bind(kind, r))
		row.add_child(b)
		box.add_child(row)


func _pick_folder(kind: String) -> void:
	_dialog_kind = kind
	if _dialog == null:
		_dialog = FileDialog.new()
		_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
		_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_dialog.use_native_dialog = true
		_dialog.dir_selected.connect(func(d): add_root(_dialog_kind, d))
		add_child(_dialog)
	_dialog.popup_centered(Vector2i(900, 600))


func _heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiStyle.font(600))
	l.add_theme_font_size_override("font_size", 21)
	if _box.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size.y = UiStyle.STEP * 2
		_box.add_child(gap)
	_box.add_child(l)


func _note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	l.add_theme_font_size_override("font_size", 15)
	_box.add_child(l)


func _button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 40)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(cb)
	_box.add_child(b)


func _labeled(label: String, field: Control) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 120
	row.add_child(l)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 40
	row.add_child(field)
	_box.add_child(row)
