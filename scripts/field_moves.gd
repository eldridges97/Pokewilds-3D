class_name FieldMoves
extends RefCounted
## Field moves per species, as field_move_data.gd worked them out: by type,
## Surf for fully evolved Water types, plus each species' own extras.
const TYPE_DEFAULT_MOVE := {"GROUND": "DIG", "ELECTRIC": "POWER", "GRASS": "CUT", "ROCK": "SMASH", "FIRE": "FLASH",
	"FIGHTING": "BUILD", "FAIRY": "CHARM", "POISON": "REPEL", "DARK": "ATTACK", "PSYCHIC": "TELEPORT"}

static func moves_for(species: String) -> Array:
	var data := PokemonData.info(species)
	var types: Array = data.get("types", [])
	var result := []
	for t in types:
		if TYPE_DEFAULT_MOVE.has(t) and not TYPE_DEFAULT_MOVE[t] in result: result.append(TYPE_DEFAULT_MOVE[t])
	if "WATER" in types and bool(data.get("fully_evolved", false)): result.append("SURF")
	for mv in data.get("special", []):
		if not mv in result: result.append(mv)
	return result
