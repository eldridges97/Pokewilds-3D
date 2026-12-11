class_name PokemonData
extends RefCounted
## Species and move data from the 2D build (data/pokemon_db.json), with the
## calls the battle engine uses. Art lives in assets/mon/<species>/.

const DATABASE_PATH := "res://data/pokemon_db.json"
static var _database := {}

const SOURCE_FORM_IDS := {
	"araichu": "raichu_alolan", "aexeggutor": "exeggutor_alolan",
	"amarowak": "marowak_alolan", "gdarumaka": "darumaka_galarian",
	"darmanitanzen": "darmanitan_zenmode", "aegislash": "aegislash_shield",
	"gyamask": "yamask_galarian",
	"gdarmanitan": "darmanitan_galarian", "gdarmanitanzen": "darmanitan_galarian_zenmode"
}

static func _ensure_loaded() -> void:
	if not _database.is_empty(): return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATABASE_PATH))
	_database = parsed if typeof(parsed) == TYPE_DICTIONARY else {"species": {}, "moves": {}}
	var implemented: Dictionary = _database.get("moves", {})
	for entry in (_database.get("species", {}) as Dictionary).values():
		var supported: Array = []
		for learned in entry.get("learnset", []):
			if implemented.has(String(learned.get("move", ""))): supported.append(learned)
		entry["learnset"] = supported

static func all_species() -> Array[String]:
	_ensure_loaded()
	var result: Array[String] = []
	for key in (_database.get("species", {}) as Dictionary).keys(): result.append(String(key))
	result.sort()
	return result

static func canonical_species(species: String) -> String:
	var key := species.to_lower().replace(" ", "_")
	return String(SOURCE_FORM_IDS.get(key, key))

static func source_species(species: String) -> String:
	var key := canonical_species(species)
	for original in SOURCE_FORM_IDS:
		if SOURCE_FORM_IDS[original] == key: return String(original)
	return key

static func info(species: String) -> Dictionary:
	_ensure_loaded()
	var all: Dictionary = _database.get("species", {})
	var key := canonical_species(species)
	var entry := (all.get(key, {}) as Dictionary).duplicate(true)
	if key == "nidoran_m": entry["name"] = "NIDORAN♂"
	elif key == "nidoran_f": entry["name"] = "NIDORAN♀"
	return entry

static func move_info(move_name: String) -> Dictionary:
	_ensure_loaded()
	var moves: Dictionary = _database.get("moves", {})
	return (moves.get(move_name.to_upper().replace(" ", "_"), {}) as Dictionary).duplicate(true)

static func evolution_rules(record: Dictionary) -> Array:
	var species := canonical_species(String(record.get("species", "")))
	if species == "combee" and String(record.get("gender", "")).to_lower() == "female":
		return [{"method": "EVOLVE_LEVEL", "parameter": "21", "species": "vespiquen"}]
	return info(species).get("evolutions", [])

static func all_moves() -> Array[String]:
	_ensure_loaded()
	var result: Array[String] = []
	for key in (_database.get("moves", {}) as Dictionary).keys(): result.append(String(key))
	result.sort()
	return result

static func is_shiny(record: Dictionary) -> bool:
	return bool(record.get("shiny", record.get("is_shiny", record.get("isShiny", false))))

static func battle_display_name(species: String) -> String:
	var key := canonical_species(species)
	if key == "nidoran_m": return "NIDORAN♂"
	if key == "nidoran_f": return "NIDORAN♀"
	return String(info(species).get("name", key.to_upper()))

static func texture(species: String, kind: String = "overworld", _shiny := false) -> Texture2D:
	var path := "res://assets/mon/%s/%s.png" % [source_species(species), kind]
	if not ResourceLoader.exists(path): path = "res://assets/mon/%s/%s.png" % [canonical_species(species), kind]
	return load(path) if ResourceLoader.exists(path) else null
