class_name Wild
extends Node
## Wild Pokémon from the 2D build's route lists, by the ground they stand
## on: they appear out of sight around you, wander, and go when you move far
## off. Walk into one to battle it.

const MAX := 12
const NEAR := 10.0
const FAR := 34.0
## Ground layer -> route (IslandGen.G order).
const ROUTES := {0: ["meadow1", "forest1"], 1: ["beach1", "beach2"], 2: ["mountain1"], 3: ["savanna1", "savanna2"],
	4: ["forest1", "maple1"], 5: ["mountain1", "badlands1"], 6: ["desert1", "sand_pit1"], 7: ["badlands1"],
	8: ["volcano1"], 9: ["ash_field1"], 10: ["snow1"], 11: ["glacier1", "iceberg1"], 12: ["swamp1", "mangrove1"],
	13: ["swamp1"], 14: ["alpine1"], 15: ["taiga1"], 16: ["graveyard_haunted1", "graveyard1"], 17: ["mudflat1"],
	18: ["meadow1"], 19: ["salt_flat1"]}

var main: Node
var root: Node3D
var mons: Array[MonActor] = []
var rng := RandomNumberGenerator.new()
var tick := 0.0
var repel := 0.0

func reset(parent: Node3D) -> void:
	mons.clear()
	if root != null and is_instance_valid(root): root.queue_free()
	root = Node3D.new()
	parent.add_child(root)
	rng.randomize()

func _process(delta: float) -> void:
	if root == null or not is_instance_valid(root) or main.battle.active: return
	var p: Vector3 = main.player.global_position
	tick -= delta
	if tick <= 0.0:
		tick = 0.2 if mons.size() < 6 else 0.7
		for m in mons.duplicate():
			if Vector2(m.position.x - p.x, m.position.z - p.z).length() > FAR + 6.0:
				mons.erase(m)
				m.queue_free()
		repel -= 0.7
		if mons.size() < MAX and repel <= 0.0: _spawn(p)
	for m in mons:
		m.wait -= delta
		if m.wait <= 0.0 and not m.step_to(m.target, delta, main.ground_y):
			m.wait = rng.randf_range(1.0, 4.0)
			var t := m.position + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
			if _walkable(t.x, t.z): m.target = t
		elif m.wait > 0.0:
			m.step_to(m.position, delta, main.ground_y)
		if Vector2(m.position.x - p.x, m.position.z - p.z).length() < 0.9 and not main.menu.is_open:
			mons.erase(m)
			main.battle.start(m.record, m)
			return

func _walkable(x: float, z: float) -> bool:
	if main.cave != null: return true
	var g: IslandGen = main.gen
	if x < 1 or z < 1 or x > IslandGen.SIZE - 2 or z > IslandGen.SIZE - 2: return false
	if g.water_depth(x, z) > 0.2: return false
	return absf(g.height_at(x + 0.5, z) - g.height_at(x - 0.5, z)) < 0.6 and absf(g.height_at(x, z + 0.5) - g.height_at(x, z - 0.5)) < 0.6

func _spawn(p: Vector3) -> void:
	for attempt in 6:
		var a := rng.randf() * TAU
		var r := rng.randf_range(NEAR, FAR)
		var x := p.x + cos(a) * r
		var z := p.z + sin(a) * r
		if not _walkable(x, z): continue
		if main.cave == null and main.gen.water_depth(x, z) > 0.05: continue
		var route := ""
		if main.cave != null:
			if absf(x - Cave.ORIGIN.x - Cave.W * 0.5) > Cave.W * 0.5 or absf(z - Cave.ORIGIN.z - Cave.H * 0.5) > Cave.H * 0.5: continue
			if main.cave.blocked(x, z): continue
			route = "cave_deep1" if z < Cave.ORIGIN.z + Cave.H * 0.4 else "cave_rock1"
		elif main.landmarks.area(Vector3(x, 0, z)) != "":
			route = "pkmnmansion1" if main.landmarks.area(Vector3(x, 0, z)) == "mansion" else "ruins1_inner"
			if route == "pkmnmansion1" and main.clock.is_night(): route = "graveyard_haunted1"
		else:
			var k := int(z) * IslandGen.SIZE + int(x)
			var g: int = main.gen.ground_id[k]
			var routes: Array = ROUTES.get(g, ["meadow1"])
			route = routes[rng.randi() % routes.size()]
			if g == 4 and main.gen.temp[k] > 0.66: route = ["deep_forest", "bamboo_grove1", "mushroom_forest1"][rng.randi() % 3]
		var pool: Array = SourceRouteData.ALLOWED_POKEMON.get(route, []).duplicate()
		pool.append_array(SourceRouteData.EXTRA_POKEMON.get(route, []))
		var night: bool = main.clock.is_night()
		pool = pool.filter(func(s): return PokemonData.texture(s) != null and not (night and s in SourceRouteData.DAY_POKEMON) and not (not night and s in SourceRouteData.NIGHT_POKEMON))
		if pool.is_empty(): continue
		# Each region favours its own generation's species.
		var gen_no: int = main.region_gen()
		var local := pool.filter(func(s): return main.gen_of(s) == gen_no)
		if local.size() >= 2 and rng.randf() < 0.6: pool = local
		var species: String = pool[rng.randi() % pool.size()]
		var level := clampi(3 + int(main.ground_y(x, z) * 1.2) + rng.randi_range(-1, 3), 2, 40)
		var legend: String = main.features.legend_for(x, z)
		if legend != "":
			species = legend
			level = Features.Rare.level(legend)
		var m := MonActor.new()
		root.add_child(m)
		m.position = Vector3(x, main.ground_y(x, z), z)
		m.setup(BattleEngine.make_pokemon(species, level, rng))
		mons.append(m)
		return
