class_name Survival
extends Node

const CraftingData = preload("res://scripts/crafting_data.gd")
## The 2D build's survival loop in 3D: gather (logs, grass, hard stone,
## flowers, apricorns), team Pokémon harvest materials over time, craft at a
## campfire or kiln (crafting_data.gd recipes), set builds down, fish with a
## rod, heal by a campfire.

## Builds that stand in the open, with their art.
const BUILD_ART := {"TORCH": "torch1", "CAMPFIRE": "campfire1", "STORAGE BOX": "chest1", "FENCE": "fence1",
	"STATUE": "statue1", "GRAVE": "gravestone1", "KILN": "ball_kiln1", "FLOWERS": "../flora/petals_flower1"}
const DIRS := [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(1, 0, 0)]

var main: Node
var bag := {}
var bag_label: Label
var placed: Node3D
var houses: Houses
var stations: Array = []          # [name, position]
var harvest_time := {}            # team index -> seconds
var mode := ""                    # "HEADBUTT" or "DIG": what Act does
var again: Button                 # repeats the last build where you face
var rng := RandomNumberGenerator.new()

func setup(layer: CanvasLayer, m: Node) -> void:
	main = m
	rng.randomize()
	bag_label = Label.new()
	bag_label.position = Vector2(12, 40)
	bag_label.add_theme_font_size_override("font_size", 20)
	bag_label.add_theme_color_override("font_outline_color", Color.BLACK)
	bag_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(bag_label)
	again = Button.new()
	again.add_theme_font_size_override("font_size", 24)
	again.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	again.position = Vector2(-180, -100)
	again.size = Vector2(360, 80)
	again.visible = false
	layer.add_child(again)
	_show()

func reset_world(root: Node3D) -> void:
	placed = Node3D.new()
	root.add_child(placed)
	houses = Houses.new()
	houses.main = main
	root.add_child(houses)
	stations.clear()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_E: act()
		if e.keycode == KEY_C or e.keycode == KEY_ESCAPE: main.menu.toggle()

func give(item: String, n := 1) -> void:
	bag[item] = int(bag.get(item, 0)) + n
	_show()

func take(item: String, n := 1) -> bool:
	if int(bag.get(item, 0)) < n: return false
	bag[item] -= n
	if bag[item] <= 0: bag.erase(item)
	_show()
	return true

func toast(s: String) -> void:
	main.status.text = s
	var t := s
	get_tree().create_timer(1.8).timeout.connect(func(): if main.status.text == t: main.status.text = "")

func _front() -> Vector3:
	var p: Player = main.player
	return p.global_position + DIRS[p.facing] * 1.0

func near_station(name: String) -> bool:
	for s in stations:
		if s[0] == name and s[1].distance_to(main.player.global_position) < 3.0: return true
	return false

func act() -> void:
	if main.battle.active or main.menu.is_open: return
	if near_station("CAMPFIRE") and main.party.needs_heal():
		main.party.heal_all()
		toast("Your team rested by the fire.")
		return
	var f := _front()
	if main.landmarks.act(f): return
	# Fishing: face deep enough water with a rod.
	if main.cave == null and main.gen.water_depth(f.x, f.z) > 0.4 and main.gen.water_depth(f.x, f.z) < 90.0:
		var rod := ""
		for r in ["SUPER ROD", "GOOD ROD", "OLD ROD"]:
			if int(bag.get(r, 0)) > 0:
				rod = r
				break
		if rod != "":
			_fish(rod, f)
			return
	if mode == "HEADBUTT":
		for o in Flora.objects:
			if (o[0].contains("tree") or o[0].contains("palm")) and Vector2(o[1].x - f.x, o[1].z - f.z).length() < 1.3:
				main.features.headbutt(f)
				return
	if mode == "DIG" and main.features.dig(f): return
	var got: String = Flora.take(f, 1.3)
	if got == "": return
	if main.cave == null: main.save.log_event(["take", Flora.last_pos])
	main.sfx("cut1")
	if got.contains("tree") or got.contains("palm") or got.begins_with("bamboo") or got.contains("stump"):
		give("LOG", 1 if got.begins_with("bamboo") or got.contains("stump") else 2)
		if rng.randf() < 0.35 and not got.contains("palm") and not got.contains("dead"): give(CraftingData.APRICORNS[rng.randi() % 7])
	elif got in ["bush2_color", "bush_savanna1"]:
		give("GRASS")
		if rng.randf() < 0.5: give(CraftingData.APRICORNS[rng.randi() % 7])
	elif got in ["tall_tuft", "reed_flower1", "swamp_cattail1"]:
		give("GRASS")
	elif got.contains("flower") or got.begins_with("petals"):
		give("FLOWERS")
	elif got.contains("mushroom"):
		give("MIRACLE SEED") if rng.randf() < 0.3 else give("GRASS")
	elif got.contains("rock") or got.contains("boulder") or got.contains("spike") or got.contains("stalagmite"):
		give("HARD STONE")
	elif got.begins_with("cave_crystal"):
		give(["STAR PIECE", "MOON STONE", "FIRE STONE", "THUNDERSTONE", "DUSK STONE"][rng.randi() % 5])
	elif got.begins_with("cactus") or got.begins_with("aloe"):
		give("BERRY JUICE")

func _fish(rod: String, at: Vector3) -> void:
	var k := int(at.z) * IslandGen.SIZE + int(at.x)
	var sea: bool = main.gen.water_kind[k] == 1
	var pool: Array = SourceRouteData.ALLOWED_POKEMON.get("sand_fishing1" if sea else "wooded_lake_fishing1", ["magikarp"]).duplicate()
	if rod != "OLD ROD": pool.append_array(SourceRouteData.good_rod_pokemon())
	if rod == "SUPER ROD": pool.append_array(SourceRouteData.super_rod_pokemon())
	pool = pool.filter(func(s): return PokemonData.texture(s, "front") != null)
	if pool.is_empty() or rng.randf() < 0.35:
		toast("Not even a nibble...")
		return
	var lv: int = {"OLD ROD": 5, "GOOD ROD": 15, "SUPER ROD": 28}[rod] + rng.randi_range(-2, 4)
	toast("Oh! A bite!")
	main.battle.start(BattleEngine.make_pokemon(pool[rng.randi() % pool.size()], lv, rng), null)

## Crafting: the recipes the menu shows here.
func recipes() -> Array:
	var list: Array = []
	for r in CraftingData.build_recipes():
		if BUILD_ART.has(r.name) or Houses.handles(r.name): list.append(r)
	if near_station("CAMPFIRE"): list.append_array(CraftingData.CAMPFIRE_RECIPES)
	if near_station("KILN"): list.append_array(CraftingData.KILN_RECIPES)
	if near_station("PEDESTAL"): list.append_array(CraftingData.REGI_RECIPES)
	return list

func can_craft(r: Dictionary) -> bool:
	for k in r.cost:
		if k == "ANY APRICORN":
			var n := 0
			for a in CraftingData.APRICORNS: n += int(bag.get(a, 0))
			if n < r.cost[k]: return false
		elif int(bag.get(k, 0)) < r.cost[k]: return false
	return true

func craft(r: Dictionary) -> void:
	if r in CraftingData.REGI_RECIPES:
		main.features.wake_regi(r)
		return
	if not can_craft(r):
		toast("Not enough materials.")
		return
	for k in r.cost:
		if k == "ANY APRICORN":
			var left: int = r.cost[k]
			for a in CraftingData.APRICORNS:
				while left > 0 and take(a): left -= 1
		else: take(k, r.cost[k])
	if Houses.handles(r.name) and r in CraftingData.build_recipes():
		if not houses.place(r.name, _front()):
			for k in r.cost: give(k, r.cost[k])
			toast("Something is in the way.")
			return
		main.save.log_event(["house", r.name, _front()])
		toast("Built %s." % String(r.get("display_name", r.name)).capitalize())
		again.text = "Build %s again" % String(r.get("display_name", r.name)).capitalize()
		for c in again.pressed.get_connections(): again.pressed.disconnect(c.callable)
		again.pressed.connect(func(): craft(r))
		again.visible = true
	elif BUILD_ART.has(r.name) and r in CraftingData.build_recipes():
		main.save.log_event(["place", r.name, _place(r)])
		toast("Built a %s." % r.name.capitalize())
	else:
		give(r.name)
		toast("Made a %s." % r.name.capitalize())

## A saved build put back where it stood.
func place_named(name: String, at: Vector3) -> void:
	for r in CraftingData.build_recipes():
		if r.name == name:
			_place(r, at)
			return

func _place(r: Dictionary, at = null) -> Vector3:
	var p: Vector3 = _front() if at == null else at
	p.y = main.ground_y(p.x, p.z)
	var tex: Texture2D = load("res://assets/build/%s.png" % BUILD_ART[r.name])
	var quad := QuadMesh.new()
	quad.size = Vector2(tex.get_width(), tex.get_height()) * Flora.PX
	quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sprite.gdshader")
	m.set_shader_parameter("tex", tex)
	mi.material_override = m
	mi.position = p
	placed.add_child(mi)
	if r.has("station"): stations.append([r.station, p])
	if r.name in ["TORCH", "CAMPFIRE"]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.35)
		l.omni_range = 5.0 if r.name == "TORCH" else 8.0
		l.light_energy = 1.5
		l.position = p + Vector3(0, 0.8, 0)
		placed.add_child(l)
	if r.get("solid", false):
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.9, 1.2, 0.9)
		cs.shape = box
		body.position = p + Vector3(0, 0.6, 0)
		body.add_child(cs)
		placed.add_child(body)
	return p

## Team Pokémon bring materials now and then (pokemon_ecology.gd yields;
## Dark types only at night).
func _process(delta: float) -> void:
	if main.party == null: return
	for n in main.party.team.size():
		var p: Dictionary = main.party.team[n]
		if p.hp <= 0: continue
		var species: String = p.species
		if PokemonEcology.requires_night(species) and not main.clock.is_night(): continue
		harvest_time[n] = float(harvest_time.get(n, 0.0)) + delta
		if harvest_time[n] >= PokemonEcology.harvest_seconds(species):
			harvest_time[n] = 0.0
			var items := PokemonEcology.harvest_items(species)
			var item: String = items[rng.randi() % items.size()]
			give(item)
			toast("%s found %s!" % [PokemonData.battle_display_name(species).capitalize(), item.to_lower()])

func _show() -> void:
	var parts := []
	for k in ["LOG", "GRASS", "HARD STONE", "POKE BALL"]:
		if int(bag.get(k, 0)) > 0: parts.append("%s %d" % [k.capitalize(), bag[k]])
	bag_label.text = "Bag: " + ("  ".join(parts) if parts else "empty")
