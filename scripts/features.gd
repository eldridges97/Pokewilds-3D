class_name Features
extends Node
## The 2D build's rarer systems in 3D: roaming legendaries in their home
## biomes (rare_biome_legendaries.gd odds and conditions), the Regi
## pedestal deep in caves, fossils from digging, eggs from team pairs,
## planting saplings, Dig and Headbutt.

const Rare = preload("res://scripts/rare_biome_legendaries.gd")
const CraftingData = preload("res://scripts/crafting_data.gd")
const FOSSILS := {"OLD AMBER": "aerodactyl", "HELIX FOSSIL": "omanyte", "DOME FOSSIL": "kabuto", "CLAW FOSSIL": "anorith",
	"ROOT FOSSIL": "lileep", "SHIELD FOSSIL": "shieldon", "SKULL FOSSIL": "cranidos"}
const DIG_LOOT := {"MOUNTAIN": ["THUNDERSTONE"], "VOLCANO": ["FIRE STONE"], "DEEP_FOREST": ["DAWN STONE", "SHINY STONE"],
	"FOREST": ["LEAF STONE"], "SNOW": ["ICE STONE"], "DESERT": ["OLD AMBER", "DOME FOSSIL", "HELIX FOSSIL", "CLAW FOSSIL",
	"ROOT FOSSIL", "SHIELD FOSSIL", "SKULL FOSSIL", "SUN STONE", "FIRE STONE"], "BEACH": ["WATER STONE", "BIG PEARL", "STAR PIECE"],
	"GRAVEYARD": ["DUSK STONE"]}
## Dug ground gives its soil (Player.buildTileRequirements materials).
const DIG_MATERIAL := {"BEACH": "SOFT SAND", "DESERT": "DRY SAND", "MOUNTAIN": "LIGHT CLAY", "SNOW": "NEVERMELTICE",
	"FOREST": "GRASS", "VOLCANO": "ASHEN SOIL", "GRAVEYARD": "CURSED SOIL", "SAVANNA": "DRY SOIL",
	"WOODED_LAKE": "DAMP SOIL", "DEEP_FOREST": "MYSTIC SOIL"}

var main: Node
var rng := RandomNumberGenerator.new()
var egg_timer := 0.0
var last_pos := Vector3.ZERO
var saplings: Array = []      # [node, position, grows_at_day]
var stalker: MonActor         # a night ghost or Cacturne coming for you
var stalk_timer := 60.0

func _ready() -> void:
	rng.randomize()

## Old biome name for a spot on the island.
func biome_at(x: float, z: float) -> String:
	if main.gen == null: return "FOREST"
	if main.cave != null: return "RUINS" if z < Cave.ORIGIN.z + Cave.H * 0.4 else "MOUNTAIN"
	var gen: IslandGen = main.gen
	var k := clampi(int(z), 0, IslandGen.SIZE - 1) * IslandGen.SIZE + clampi(int(x), 0, IslandGen.SIZE - 1)
	for d in [3, -3, 3 * IslandGen.SIZE, -3 * IslandGen.SIZE]:
		var q: int = k + d
		if q >= 0 and q < gen.water_kind.size() and gen.water_kind[q] == 3: return "RIVER"
		if q >= 0 and q < gen.water_kind.size() and gen.water_kind[q] == 2:
			return "OASIS" if gen.ground_id[k] in [IslandGen.G.DESERT, IslandGen.G.SAND] else "WOODED_LAKE"
	match int(gen.ground_id[k]):
		IslandGen.G.SAND, IslandGen.G.SALT, IslandGen.G.MUDFLAT: return "BEACH"
		IslandGen.G.DESERT, IslandGen.G.BADLANDS: return "DESERT"
		IslandGen.G.VOLCANO, IslandGen.G.ASH: return "VOLCANO"
		IslandGen.G.SNOW, IslandGen.G.ICE, IslandGen.G.TAIGA: return "SNOW"
		IslandGen.G.FLOOR, IslandGen.G.ALPINE, IslandGen.G.DIRT: return "MOUNTAIN"
		IslandGen.G.SWAMP_MUD, IslandGen.G.SWAMP_GRASS: return "WOODED_LAKE"
		IslandGen.G.HAUNTED: return "GRAVEYARD"
		IslandGen.G.SAVANNA: return "SAVANNA"
		IslandGen.G.TALL: return "DEEP_FOREST" if gen.temp[k] > 0.66 else "FOREST"
	return "FOREST"

## A roaming legendary for this spot, or "".
func legend_for(x: float, z: float) -> String:
	var biome := biome_at(x, z)
	var w: String = main.clock.weather
	var weather: Array = {"clear": ["clear"], "rain": ["rain", "storm"], "snow": ["snow", "blizzard"], "fog": ["fog"]}.get(w, [w])
	var seasons := ["spring", "summer", "autumn", "winter"]
	for s in Rare.HABITATS:
		if main.menu.caught.has(s) or s in ["dialga", "palkia", "giratina", "arceus"]: continue
		var homes := Rare.biomes(s)
		if not ("ANYWHERE" in homes or biome in homes): continue
		var c: Dictionary = Rare.CONDITIONS.get(s, {})
		if c.has("time") and (c.time == "night") != main.clock.is_night(): continue
		if c.has("weather") and not weather.any(func(x): return x in c.weather): continue
		if c.has("season") and not seasons[main.clock.season()] in c.season: continue
		if PokemonData.texture(s) == null: continue
		if rng.randi_range(0, Rare.odds(s) / 8) == 0: return s
	return ""

func _process(delta: float) -> void:
	if main == null or main.party == null or main.battle.active: return
	var p: Vector3 = main.player.global_position
	var walked := Vector2(p.x - last_pos.x, p.z - last_pos.z).length()
	last_pos = p
	if walked < 3.0: _hatch(walked)
	_night(delta, p)
	# Eggs: two team members who can breed leave one now and then.
	egg_timer += delta
	if egg_timer > 300.0:
		egg_timer = 0.0
		var team: Array = main.party.team
		for a in team.size():
			for b in range(a + 1, team.size()):
				if PokemonEcology.can_mate(team[a], team[b]) and main.party.eggs.size() < 6 and rng.randf() < 0.5:
					var egg := PokemonEcology.egg_record(team[a], team[b], rng)
					main.party.eggs.append([egg, 20.0 * float(PokemonData.info(egg.species).get("egg_cycles", 20))])
					main.survival.toast("An egg was found!")
					return
	# Saplings grow into apricorn trees after a day.
	for s in saplings.duplicate():
		if main.clock.time >= s[2]:
			saplings.erase(s)
			s[0].queue_free()
			Flora.grow_tree(main.world_root, s[1], "tree_oak1")

## Night events (CycleDayNight, SpawnGhost, Cacturnt): after dark a ghost
## drifts after you in deep forest, graveyards and wooded lakes, and in the
## desert a Cacturne stirs. Light from a torch or campfire keeps them off.
func _night(delta: float, p: Vector3) -> void:
	if stalker != null and is_instance_valid(stalker):
		if not main.clock.is_night():
			stalker.queue_free()
			stalker = null
			return
		var to := Vector3(p.x, 0, p.z)
		stalker.speed = 2.6
		stalker.step_to(to, delta, main.ground_y)
		if Vector2(stalker.position.x - p.x, stalker.position.z - p.z).length() < 0.9:
			var rec := stalker.record
			stalker.queue_free()
			stalker = null
			main.battle.start(rec, null)
		return
	if not main.clock.is_night() or main.cave != null or main.debug.flags.get("no_ghosts", false): return
	for s in main.survival.stations:
		if s[0] == "CAMPFIRE" and s[1].distance_to(p) < 8.0: return
	stalk_timer -= delta
	if stalk_timer > 0.0: return
	stalk_timer = rng.randf_range(60.0, 140.0)
	var biome := biome_at(p.x, p.z)
	var species := ""
	if biome in ["DEEP_FOREST", "GRAVEYARD", "WOODED_LAKE"]: species = ["gastly", "gastly", "haunter", "gengar"][rng.randi() % 4]
	elif biome == "DESERT": species = "cacturne"
	if species == "": return
	stalker = MonActor.new()
	main.world_root.add_child(stalker)
	var a := rng.randf() * TAU
	stalker.position = p + Vector3(cos(a), 0, sin(a)) * 14.0
	stalker.setup(BattleEngine.make_pokemon(species, rng.randi_range(18, 30), rng))
	main.survival.toast("Something is following you..." if species != "cacturne" else "A cactus is moving!")

func _hatch(walked: float) -> void:
	for e in main.party.eggs.duplicate():
		e[1] -= walked
		if e[1] <= 0.0:
			main.party.eggs.erase(e)
			var rec: Dictionary = e[0]
			var p := BattleEngine.make_pokemon(rec.species, 1, rng, {"nature": rec.get("nature", "HARDY"), "ivs": rec.get("ivs", {}), "shiny": rec.get("shiny", false)})
			main.survival.toast(main.party.add(p).replace("joined", "hatched and joined"))
			main.menu.caught[PokemonData.canonical_species(p.species)] = 1

## Act with Dig on open ground: its soil, and now and then something buried.
func dig(at: Vector3) -> bool:
	if not "DIG" in main.menu.field_moves() or main.cave != null: return false
	var biome := biome_at(at.x, at.z)
	main.survival.give(DIG_MATERIAL.get(biome, "SOFT SAND"))
	if rng.randf() < 0.2 and DIG_LOOT.has(biome):
		var item: String = DIG_LOOT[biome][rng.randi() % DIG_LOOT[biome].size()]
		main.survival.give(item)
		main.survival.toast("Found %s buried here!" % item.to_lower())
	else:
		main.survival.toast("Dug up some %s." % String(DIG_MATERIAL.get(biome, "SOFT SAND")).to_lower())
	return true

## Headbutt a tree: sometimes a Pokémon falls out.
func headbutt(at: Vector3) -> bool:
	if not "HEADBUTT" in main.menu.field_moves(): return false
	if rng.randf() > 0.4:
		main.survival.toast("Nothing fell from the tree.")
		return true
	var pool: Array = SourceRouteData.ALLOWED_POKEMON.get("forest1", []).filter(func(s): return PokemonData.texture(s, "front") != null)
	main.survival.toast("HEADBUTT! A Pokémon fell from the tree!")
	main.battle.start(BattleEngine.make_pokemon(pool[rng.randi() % pool.size()], rng.randi_range(4, 12), rng), null)
	return true

## Plant an apricorn or Miracle Seed: a sapling that grows in a day.
func plant(item: String, at: Vector3) -> bool:
	if main.cave != null or not main.survival.take(item): return false
	at.y = main.ground_y(at.x, at.z)
	sapling(at, main.clock.time + 1.0)
	main.save.log_event(["plant", at, main.clock.time + 1.0])
	main.survival.toast("Planted. It will grow in a day.")
	return true

## Forget the last island's saplings and stalker.
func reset() -> void:
	saplings.clear()
	if stalker != null and is_instance_valid(stalker): stalker.queue_free()
	stalker = null

func sapling(at: Vector3, grows: float) -> void:
	if main.clock.time >= grows:
		Flora.grow_tree(main.world_root, at, "tree_oak1")
		return
	var t: Texture2D = load("res://assets/build/tree_planted.png")
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.5)
	quad.center_offset = Vector3(0, 0.75, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sprite.gdshader")
	m.set_shader_parameter("tex", t)
	mi.material_override = m
	mi.position = at
	main.world_root.add_child(mi)
	saplings.append([mi, at, grows])

## The Regi pedestal: offer 47 of a material and a Spell Tag (REGI_RECIPES).
func pedestal_recipes() -> Array:
	return CraftingData.REGI_RECIPES

func wake_regi(r: Dictionary) -> void:
	var species := String(r.name).to_lower()
	if main.menu.caught.has(species):
		main.survival.toast("Only silence answers.")
		return
	if not main.survival.can_craft(r):
		main.survival.toast("The pedestal wants: " + ", ".join(r.cost.keys().map(func(k): return "%d %s" % [r.cost[k], String(k).to_lower()])))
		return
	for k in r.cost: main.survival.take(k, r.cost[k])
	if main.menu.is_open: main.menu.toggle()
	main.battle.start(BattleEngine.make_pokemon(species, 50, rng), null)

## Fossils come back to life at a kiln.
func revive(item: String) -> void:
	if not main.survival.near_station("KILN"):
		main.survival.toast("Bring it to a kiln.")
		return
	if not main.survival.take(item): return
	var p := BattleEngine.make_pokemon(FOSSILS[item], 20, rng)
	main.menu.caught[FOSSILS[item]] = 1
	main.survival.toast(main.party.add(p).replace("joined", "was revived and joined"))
