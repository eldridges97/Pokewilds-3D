class_name Landmarks
extends Node
## The old build's landmarks on islands that have room: the Pokémon Mansion
## (its own route and music; at night the statue wakes Mega Gengar) and
## Unown ruins (pillars round a portal that calls an Unown once a day).
## Also Regigigas, who wakes at a cave pedestal once the three Regi are
## caught.

const L := "res://assets/landmark/"
const MANSION_H := 3.6

var main: Node
var root: Node3D
var mansion := Rect2()          # footprint, world metres
var ruins := Rect2()
var statue := Vector3.INF
var portal := Vector3.INF
var roof: Node3D
var beaten := {}                # boss key -> true (saved)
var unown_day := -1
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()

func _mat(name: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(L + name + ".png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.texture_repeat = true
	m.roughness = 1.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	return m

func _box(at: Vector3, size: Vector3, m: Material, parent: Node3D, solid := true) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Houses.cube(size)
	Houses.capped(mi, m, parent == roof)
	mi.position = at
	parent.add_child(mi)
	if solid: _body(at, size)

func _body(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	body.position = at
	body.add_child(cs)
	root.add_child(body)

func _sprite(name: String, at: Vector3, solid := false) -> void:
	var t: Texture2D = load(L + name + ".png")
	var quad := QuadMesh.new()
	quad.size = Vector2(t.get_width(), t.get_height()) * Flora.PX
	quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sprite.gdshader")
	m.set_shader_parameter("tex", t)
	mi.material_override = m
	mi.position = at
	root.add_child(mi)
	if solid: _body(at + Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 0.8))

func _floor(name: String, rect: Rect2, y: float) -> void:
	var q := PlaneMesh.new()
	q.size = rect.size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m := _mat(name)
	m.uv1_scale = Vector3(rect.size.x / 1.5, rect.size.y / 1.5, 1)
	mi.material_override = m
	mi.position = Vector3(rect.get_center().x, y + 0.03, rect.get_center().y)
	root.add_child(mi)

func build(gen: IslandGen, parent: Node3D) -> void:
	root = Node3D.new()
	parent.add_child(root)
	mansion = Rect2()
	ruins = Rect2()
	statue = Vector3.INF
	portal = Vector3.INF
	roof = null
	if gen.sites.has("mansion"): _mansion(gen, gen.sites.mansion)
	if gen.sites.has("ruins"): _ruins(gen, gen.sites.ruins)

func _mansion(gen: IslandGen, c: Vector2i) -> void:
	var y := gen.height_at(c.x, c.y)
	var w := 13
	var d := 11
	var x0 := c.x - w / 2
	var z0 := c.y - d / 2
	mansion = Rect2(x0, z0, w, d)
	_floor("pkmnmansion_floor1", mansion, y)
	var wall := _mat("pkmnmansion_ext_windows")
	var front := _mat("pkmnmansion_ext_S_windows")
	var inner := _mat("pkmnmansion_wall")
	for i in w:
		for j in d:
			var edge := i == 0 or j == 0 or i == w - 1 or j == d - 1
			if not edge: continue
			if j == d - 1 and absi(i - w / 2) <= 0: continue   # the door
			var at := Vector3(x0 + i + 0.5, y + MANSION_H * 0.5, z0 + j + 0.5)
			_box(at, Vector3(1, MANSION_H, 1), front if j == d - 1 else (inner if j == 0 else wall), root)
	# Lintel over the door.
	_box(Vector3(c.x + 0.5, y + MANSION_H - 0.3, z0 + d - 0.5), Vector3(1, 0.6, 1), front, root, false)
	# Inner wall splitting the hall, with a gap.
	for i in range(1, w - 1):
		if absi(i - w / 2) <= 1: continue
		_box(Vector3(x0 + i + 0.5, y + MANSION_H * 0.5, z0 + 4.5), Vector3(1, MANSION_H, 1), inner, root)
	roof = Node3D.new()
	root.add_child(roof)
	_box(Vector3(c.x + 0.5, y + MANSION_H + 0.25, c.y + 0.5), Vector3(w + 0.2, 0.5, d + 0.2), _mat("pkmnmansion_roof"), roof, false)
	statue = Vector3(c.x + 0.5, y, z0 + 2.0)
	_sprite("pkmnmansion_statue1", statue, true)
	for s in [Vector3(x0 + 1.5, y, z0 + 1.3), Vector3(x0 + w - 1.5, y, z0 + 1.3)]: _sprite("pkmnmansion_shelf1", s, true)
	_floor("pkmnmansion_rug", Rect2(c.x - 1, z0 + 6, 3, 3), y + 0.01)

func _ruins(gen: IslandGen, c: Vector2i) -> void:
	var y := gen.height_at(c.x, c.y)
	ruins = Rect2(c.x - 4, c.y - 4, 9, 9)
	_floor("ruins2_floor", ruins, y)
	for n in 10:
		var a := TAU * n / 10.0
		var p := Vector3(c.x + 0.5 + cos(a) * 3.6, y, c.y + 0.5 + sin(a) * 3.6)
		_sprite("ruins1_pillar1_broken" if rng.randf() < 0.35 else "ruins1_pillar1", p, true)
	portal = Vector3(c.x + 0.5, y, c.y + 0.5)
	_floor("unown_portal", Rect2(c.x - 0.25, c.y - 0.25, 1.5, 1.5), y + 0.02)
	_sprite("ruins_statue1", Vector3(c.x + 0.5, y, c.y - 2.0), true)

## Where the player is, for spawns and music: "mansion", "ruins" or "".
func area(p: Vector3) -> String:
	if mansion.has_point(Vector2(p.x, p.z)): return "mansion"
	if ruins.has_point(Vector2(p.x, p.z)): return "ruins"
	return ""

func _process(_d: float) -> void:
	if roof != null and main.player != null:
		roof.visible = area(main.player.global_position) != "mansion"

func _boss(species: String, level: int, key: String, art := "") -> void:
	var p := BattleEngine.make_pokemon(species, level, rng)
	main.battle.start(p, null, {"boss": key, "art": art})

## A at a landmark. True if something happened.
func act(f: Vector3) -> bool:
	var me: Vector3 = main.player.global_position
	if statue != Vector3.INF and me.distance_to(statue) < 1.8:
		var key := "mega_gengar:%s" % main.save.key()
		if not main.clock.is_night() or beaten.has(key):
			main.survival.toast("A cold statue. Something stirs here after dark." if not beaten.has(key) else "The statue is silent.")
			return true
		main.survival.toast("The statue's eyes glow...")
		_boss("gengar", 60, key, "gengar_mega")
		return true
	if portal != Vector3.INF and Vector2(me.x - portal.x, me.z - portal.z).length() < 1.5:
		var day := int(main.clock.time)
		if day == unown_day:
			main.survival.toast("The portal is quiet. Come back tomorrow.")
			return true
		unown_day = day
		var forms := PokemonData.all_species().filter(func(s): return s.begins_with("unown_") and PokemonData.texture(s, "front") != null)
		main.survival.toast("The portal hums with strange letters!")
		main.battle.start(BattleEngine.make_pokemon(forms[rng.randi() % forms.size()], rng.randi_range(20, 35), rng), null, {"music": "unown1"})
		return true
	# Regigigas at a cave pedestal once the three Regi are caught.
	if main.cave != null and main.survival.near_station("PEDESTAL"):
		var c: Dictionary = main.menu.caught
		if c.has("regirock") and c.has("regice") and c.has("registeel") and not c.has("regigigas"):
			main.survival.toast("The three Regi call out... Regigigas wakes!")
			_boss("regigigas", 70, "regigigas")
			return true
	return false
