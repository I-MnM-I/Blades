extends GutTest

const NESTED := {
	"emulators": {"switch": "x {path}"},
	"ui": {"fullscreen": true, "volume": 0.6, "roots": ["a", "b"]},
}


func test_parses_recomp_toml() -> void:
	var text := "# comment\nname = \"GTA V\"\nplatform = \"360\"\ntitle_id = \"545408A7\"\nlauncher = \"run-gtav.sh\"\n"
	var d := TomlLite.parse(text)
	assert_eq(d.get("name"), "GTA V")
	assert_eq(d.get("platform"), "360")
	assert_eq(d.get("title_id"), "545408A7")
	assert_eq(d.get("launcher"), "run-gtav.sh")


func test_parses_tables_and_types() -> void:
	var text := "[emulators]\nswitch = \"x {path}\"\n[ui]\nfullscreen = true\nvolume = 0.6\nroots = [\"a\", \"b\"]\n"
	assert_eq_deep(TomlLite.parse(text), NESTED)


func test_parses_dotted_tables_and_ints() -> void:
	var d := TomlLite.parse("[a.b]\nn = 42\nneg = -3\n")
	assert_eq_deep(d, {"a": {"b": {"n": 42, "neg": -3}}})


func test_ignores_comments_and_blank_lines() -> void:
	var d := TomlLite.parse("\n# top\n\nkey = \"v\" # trailing\n\n")
	assert_eq_deep(d, {"key": "v"})


func test_string_escapes() -> void:
	var d := TomlLite.parse("s = \"a \\\"q\\\" b\\\\c\\nd\"\nh = \"x # not comment\"\n")
	assert_eq(d.get("s"), "a \"q\" b\\c\nd")
	assert_eq(d.get("h"), "x # not comment")


func test_round_trip() -> void:
	assert_eq_deep(TomlLite.parse(TomlLite.dump(NESTED)), NESTED)


func test_round_trip_top_level_and_escapes() -> void:
	var d := {"name": "it's \"x\"\\", "n": 3, "t": {"k": false}}
	assert_eq_deep(TomlLite.parse(TomlLite.dump(d)), d)


func test_bad_input_returns_empty() -> void:
	assert_eq_deep(TomlLite.parse("key = "), {})
	assert_eq_deep(TomlLite.parse("[unclosed\nk = 1"), {})
	assert_eq_deep(TomlLite.parse("just words"), {})


func test_hex_octal_binary_and_underscore_ints() -> void:
	var d := TomlLite.parse("a = 0x820A0000\nb = 0o17\nc = 0b101\nd = 1_000\n")
	assert_eq_deep(d, {"a": 0x820A0000, "b": 15, "c": 5, "d": 1000})
