class_name IgdbParse
## Builds IGDB API v4 queries and turns replies into the metadata Blades caches. No networking.

## IGDB platform ids by Blades system key or platform. "PC & Native" has no filter: those are
## mostly native ports of console games, so the console release is the right match.
const PLATFORM_IDS := {
	"Xbox 360": 12, "PS3": 9, "Switch": 130,
	"switch": 130, "wii": 5, "gamecube": 21, "psp": 38, "ds": 20, "ps2": 8, "ps1": 7,
	"snes": 19, "gba": 24, "gb": 33, "gbc": 22, "n64": 4, "nes": 18, "genesis": 29,
}
const FIELDS := "name,summary,first_release_date,cover.image_id,involved_companies.developer,involved_companies.publisher,involved_companies.company.name,platforms"
const IMAGE_BASE := "https://images.igdb.com/igdb/image/upload/"


static func platform_id(game: Game) -> int:
	if game.system != "" and PLATFORM_IDS.has(game.system):
		return PLATFORM_IDS[game.system]
	return PLATFORM_IDS.get(str(game.effective("platform")), 0)


static func search_query(title: String, platform: int) -> String:
	var escaped := title.replace("\\", "\\\\").replace("\"", "\\\"")
	var q := "search \"%s\"; fields %s;" % [escaped, FIELDS]
	if platform != 0:
		q += " where platforms = (%d);" % platform
	return q + " limit 10;"


static func id_query(igdb_id: int) -> String:
	return "fields %s; where id = %d;" % [FIELDS, igdb_id]


static func pick_best(results: Array, title: String) -> Dictionary:
	if results.is_empty():
		return {}
	var want := TitleClean.normalise(title)
	for r in results:
		if typeof(r) == TYPE_DICTIONARY and TitleClean.normalise(str(r.get("name", ""))) == want:
			return r
	return results[0] if typeof(results[0]) == TYPE_DICTIONARY else {}


static func to_meta(result: Dictionary) -> Dictionary:
	var developer := ""
	var publisher := ""
	for c in result.get("involved_companies", []):
		if typeof(c) != TYPE_DICTIONARY:
			continue
		var name := str(c.get("company", {}).get("name", ""))
		if c.get("developer", false) and developer == "":
			developer = name
		if c.get("publisher", false) and publisher == "":
			publisher = name
	var year := 0
	if result.has("first_release_date"):
		year = int(Time.get_datetime_dict_from_unix_time(int(result["first_release_date"]))["year"])
	return {
		"igdb_id": int(result.get("id", 0)),
		"name": str(result.get("name", "")),
		"summary": str(result.get("summary", "")),
		"first_release_year": year,
		"developer": developer,
		"publisher": publisher,
		"cover_image_id": str(result.get("cover", {}).get("image_id", "")) if typeof(result.get("cover")) == TYPE_DICTIONARY else "",
	}


static func cover_url(image_id: String, size := "t_cover_big_2x") -> String:
	return IMAGE_BASE + size + "/" + image_id + ".jpg"
