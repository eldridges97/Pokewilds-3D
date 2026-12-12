class_name Flora
extends RefCounted
## Trees, plants and rocks from the painted build (assets/flora), placed by
## ground layer and climate, drawn as camera-facing sprites in one batch
## per kind. Encounter grass grows in patches as swaying tufts.

const PX := 1.5 / 16.0   # metres per art pixel
const G := IslandGen.G
## Ground layer -> [sprite, chance per m², blocks?]
const RULES := {
	G.MEADOW: [["tree_large1_oak1", 0.003, true], ["tree_oak1", 0.003, true], ["tree_birch1", 0.002, true],
		["maple_tree1", 0.002, true], ["bush2_color", 0.005, true], ["petals_flower1", 0.012, false],
		["rock1_color", 0.0015, true], ["stump_mossy1", 0.0008, true]],
	G.TALL: [["tree_large1_oak1", 0.012, true], ["tree_large1_oak2", 0.012, true], ["tree_oak1", 0.012, true],
		["tree_large1_maple1", 0.008, true], ["tree_large1_birch1", 0.006, true], ["bush2_color", 0.008, true],
		["mushroom_cluster1", 0.002, false], ["mushroom_redcap1", 0.004, false], ["stump_mossy1", 0.002, true]],
	G.TAIGA: [["taiga_tree1", 0.03, true], ["tree_spruce2", 0.01, true], ["tree_pine1", 0.01, true], ["rock4", 0.003, true]],
	G.SNOW: [["tree_spruce1", 0.012, true], ["rock_ice2", 0.003, true]],
	G.ICE: [["rock_ice2", 0.004, true]],
	G.ALPINE: [["tree_spruce1", 0.008, true], ["alpine_flower1", 0.03, false], ["rock4", 0.004, true]],
	G.FLOOR: [["rock4", 0.008, true], ["rock1_color", 0.004, true]],
	G.SAVANNA: [["tree_savanna1", 0.0025, true], ["bush_savanna1", 0.008, true]],
	G.DESERT: [["cactus2", 0.003, true], ["cactus3", 0.002, true], ["cactus1", 0.003, true], ["aloe_large1", 0.0015, true], ["rock1_color", 0.001, true]],
	G.BADLANDS: [["badlands_rock1", 0.006, true], ["cactus4", 0.002, true]],
	G.VOLCANO: [["rock_volcano1", 0.008, true], ["ash_rock1", 0.004, true]],
	G.ASH: [["ash_tree1", 0.008, true], ["ash_rock1", 0.004, true]],
	G.SWAMP_MUD: [["swamp_tree10", 0.02, true], ["swamp_willowtree1", 0.01, true], ["swamp_roottree1", 0.008, true],
		["swamp_deadtree1", 0.003, true], ["swamp_glowtree1", 0.0015, true], ["swamp_cattail1", 0.02, false], ["mushroom_redcap1", 0.004, false]],
	G.SWAMP_GRASS: [["swamp_tree10", 0.012, true], ["swamp_willowtree1", 0.008, true], ["swamp_cattail1", 0.03, false]],
	G.HAUNTED: [["haunted_tree1", 0.03, true], ["haunted_tree4", 0.01, true], ["grass_mushroom1", 0.01, false], ["mushroom_giant1", 0.0008, true]],
	G.SAND: [["palm_tree2", 0.004, true], ["palm_tree3", 0.003, true]],
	G.SALT: [["salt_rock1", 0.004, true]],
	G.DIRT: [["rock1_color", 0.003, true]],
}
## Warm, wet forest becomes jungle.
const JUNGLE := [["palm_tree4", 0.01, true], ["palm_tree5", 0.008, true], ["jungle_vinetree1", 0.02, true],
	["bamboo1", 0.01, true], ["mushroom_redcap1", 0.003, false]]
## Everything placed, for gathering: [name, position, multimesh, index].
static var objects: Array = []
## Collision shape per solid position.
static var shapes := {}
const SEASONAL := ["tree_large1_oak1", "tree_large1_oak2", "tree_oak1", "tree_large1_birch1", "tree_birch1",
	"tree_large1_maple1", "maple_tree1", "bush2_color", "tall_tuft", "stump_mossy1", "swamp_tree10", "swamp_willowtree1"]
const TALL_GRASS := {G.MEADOW: 0.25, G.TALL: 0.35, G.SAVANNA: 0.3, G.ALPINE: 0.15, G.TAIGA: 0.15, G.SWAMP_GRASS: 0.3}

static func place(gen: IslandGen, parent: Node3D, seed_value: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var s := IslandGen.SIZE
	var spots := {}
	var solid: Array[Vector3] = []
	var grass_noise := FastNoiseLite.new()
	grass_noise.seed = seed_value + 77
	grass_noise.frequency = 1.0 / 11.0
	var blossom := FastNoiseLite.new()
	blossom.seed = seed_value + 91
	blossom.frequency = 1.0 / 30.0
	var h := gen.heights
	var reef := FastNoiseLite.new()
	reef.seed = seed_value + 55
	reef.frequency = 1.0 / 14.0
	var flats := {}
	for j in range(2, s - 2):
		for i in range(2, s - 2):
			var k := j * s + i
			var wk: int = gen.water_kind[k]
			if wk == 1:
				# Reefs: coral in warm shallows, kelp and weed in cold.
				var depth := -h[k]
				if depth > 0.4 and depth < 3.5 and reef.get_noise_2d(i, j) > 0.15 and rng.randf() < 0.12:
					var warm := gen.temp[k] > 0.45
					var plant := "coral%d" % rng.randi_range(1, 15) if warm and rng.randf() < 0.8 else "seaweed%d" % ([1, 2, 5, 6] if warm else [1, 2, 3, 4])[rng.randi() % 4]
					_add(spots, plant, Vector3(i + rng.randf_range(-0.4, 0.4), h[k], j + rng.randf_range(-0.4, 0.4)))
				continue
			if wk == 2:
				# Lily pads float on lakes, now and then a lotus.
				if gen.water[k] - h[k] > 0.4 and rng.randf() < 0.05:
					_add(flats, "lotus_flower1" if rng.randf() < 0.1 else "lily_flower1", Vector3(i + rng.randf_range(-0.3, 0.3), gen.water[k] + 0.03, j + rng.randf_range(-0.3, 0.3)))
				continue
			if wk != 0: continue
			if gen.near_cave(i, j): continue
			# Not on cliff faces.
			if absf(h[k + 1] - h[k - 1]) > 0.5 or absf(h[k + s] - h[k - s]) > 0.5: continue
			var g: int = gen.ground_id[k]
			var p := Vector3(i + rng.randf_range(-0.35, 0.35), h[k], j + rng.randf_range(-0.35, 0.35))
			# Stand on the ground as drawn, and not on scree, spires or rims.
			var gy := gen.height_at(p.x, p.z)
			if absf(gen.height_at(p.x + 0.6, p.z) - gen.height_at(p.x - 0.6, p.z)) > 0.45 or absf(gen.height_at(p.x, p.z + 0.6) - gen.height_at(p.x, p.z - 0.6)) > 0.45: continue
			p.y = gy
			# Reeds along lake and river banks.
			if _by_inland_water(gen, i, j) and rng.randf() < 0.25:
				_add(spots, "reed_flower1", p)
				continue
			var rules: Array = RULES.get(g, [])
			if g == G.TALL and gen.temp[k] > 0.66: rules = JUNGLE
			if g == G.MEADOW and blossom.get_noise_2d(i, j) > 0.5 and gen.temp[k] > 0.4:
				rules = [["blossom_tree1", 0.02, true], ["petals_flower1", 0.03, false]]
			if g == G.SAND and gen.moist[k] > 0.7 and gen.temp[k] > 0.55:
				rules = [["mangrove_tree1", 0.02, true]]
			var roll := rng.randf()
			var placed := false
			for r in rules:
				roll -= float(r[1])
				if roll < 0.0:
					# Alpine flowers lie flat in the grass, as the old ground tile.
					if r[0] == "alpine_flower1":
						_add(flats, r[0], p + Vector3(0, 0.03, 0))
					else:
						_add(spots, r[0], p)
					if r[2]: solid.append(p)
					placed = true
					break
			if not placed and TALL_GRASS.has(g) and grass_noise.get_noise_2d(i, j) > TALL_GRASS[g]:
				for t in 2:
					var tp := Vector3(i + rng.randf_range(-0.5, 0.5), 0.0, j + rng.randf_range(-0.5, 0.5))
					tp.y = gen.height_at(tp.x, tp.z)
					_add(spots, "tall_tuft", tp)
	var count := 0
	objects.clear()
	shapes.clear()
	for name in spots:
		var mm := _batch(parent, name, spots[name], rng)
		for n in spots[name].size(): objects.append([name, spots[name][n], mm, n])
		count += spots[name].size()
	for name in flats:
		_batch(parent, name, flats[name], rng, true)
		count += flats[name].size()
	# Trunks and rocks block the player.
	var body := StaticBody3D.new()
	for p in solid:
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.35
		cyl.height = 2.0
		cs.shape = cyl
		cs.position = p + Vector3(0, 1.0, 0)
		body.add_child(cs)
		shapes[p] = cs
	parent.add_child(body)
	return count

static func _by_inland_water(gen: IslandGen, i: int, j: int) -> bool:
	var s := IslandGen.SIZE
	for d in [1, -1, s, -s]:
		if gen.water_kind[j * s + i + d] >= 2: return true
	return false

static func _add(spots: Dictionary, name: String, p: Vector3) -> void:
	if not spots.has(name): spots[name] = []
	spots[name].append(p)

static func _batch(parent: Node3D, name: String, list: Array, rng: RandomNumberGenerator, flat := false) -> MultiMesh:
	var path := "res://assets/cave/%s.png" % name.trim_prefix("cave:") if name.begins_with("cave:") else "res://assets/flora/%s.png" % name
	var tex: Texture2D = load(path)
	if tex == null: return null
	var size := Vector2(tex.get_width(), tex.get_height()) * PX
	var quad := QuadMesh.new()
	quad.size = size
	if flat:
		quad.orientation = PlaneMesh.FACE_Y
	else:
		quad.center_offset = Vector3(0, size.y * 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = list.size()
	for n in list.size():
		var sc := rng.randf_range(0.92, 1.1)
		mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), list[n]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sprite_flat.gdshader" if flat else "res://shaders/sprite.gdshader")
	m.set_shader_parameter("tex", tex)
	if not flat:
		m.set_shader_parameter("sway", 0.06 if name == "tall_tuft" or name.begins_with("reed") or name.begins_with("seaweed") else 0.0)
		m.set_shader_parameter("seasonal", name in SEASONAL)
	mmi.material_override = m
	if size.y < 1.0 or flat:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mm

## A grown tree (from a planted sapling), gatherable like the rest.
static func grow_tree(parent: Node3D, p: Vector3, name: String) -> void:
	var mm := _batch(parent, name, [p], RandomNumberGenerator.new())
	objects.append([name, p, mm, 0])
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.35
	cyl.height = 2.0
	cs.shape = cyl
	cs.position = p + Vector3(0, 1.0, 0)
	body.add_child(cs)
	parent.add_child(body)
	shapes[p] = cs

## Removes the object nearest to p (within reach); returns its name or "".
static var last_pos := Vector3.ZERO   # where take() found its object

static func take(p: Vector3, reach: float) -> String:
	var best := -1
	var bd := reach
	for n in objects.size():
		var o: Array = objects[n]
		if o[2] == null: continue
		var d := Vector2(o[1].x - p.x, o[1].z - p.z).length()
		if d < bd:
			bd = d
			best = n
	if best < 0: return ""
	var o: Array = objects[best]
	o[2].set_instance_transform(o[3], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), o[1]))
	if shapes.has(o[1]):
		shapes[o[1]].queue_free()
		shapes.erase(o[1])
	objects.remove_at(best)
	last_pos = o[1]
	return o[0]
