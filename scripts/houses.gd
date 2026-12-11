class_name Houses
extends Node3D
## House building from the 2D build in 3D: walls, doors, windows and roofs
## in each style snap to the metre grid; step under a roof and the roofs
## lift away so you can see inside (the 3D world's interiors). Furniture
## stands where you put it.

const WALL_H := 2.4
const STYLES := ["SAVANNA", "TUNDRA", "DESERT", "LAKE", "STILT", "SNOW"]
const FURNITURE := {"BED": "house_bed1", "CLOCK": "house_clock1", "COUCH": "house_couch1", "COUCH 2": "house_couch1",
	"COUCH 3": "house_couch1", "COUCH 4": "house_couch1", "COUCH 5": "house_couch1", "PLANT": "house_plant1", "PLANT 2": "house_plant1",
	"SHELF": "house_shelf1", "STOOL": "house_stool1", "TABLE": "house_table1_default", "TRASH CAN": "house_trashcan1",
	"VANITY": "house_vanity1", "VANITY 2": "house_vanity1", "DRESSER": "house_shelf1", "PICHU DOLL": "house_plushpichu",
	"DUSKULL DOLL": "house_plushduskull", "SKITTY DOLL": "house_plushskitty", "JIGGLYPUFF DOLL": "house_plushjigglypuff",
	"CHIMNEY": "chimney1", "INDOOR WINDOW 1": "house_window1", "INDOOR WINDOW 2": "house_window1"}
const FLAT := ["FLOOR", "CARPET 1", "CARPET 2", "CARPET 3", "CARPET 4", "CARPET 5", "CARPET 6", "CARPET 7", "CARPET 8"]

var main: Node
var roofs := Node3D.new()
var cells := {}         # Vector2i -> piece name
var mats := {}

func _ready() -> void:
	add_child(roofs)

static func handles(name: String) -> bool:
	if name in FURNITURE or name in FLAT: return true
	if name in ["WALL", "ROOF", "DOOR", "WINDOW", "INTERIOR WALL"]: return true
	for s in STYLES:
		if name.begins_with(s + " "): return true
	return false

func _mat(path: String) -> StandardMaterial3D:
	if mats.has(path): return mats[path]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_repeat = true
	mats[path] = m
	return m

func place(name: String, at: Vector3) -> bool:
	var cell := Vector2i(floori(at.x), floori(at.z))
	if cells.has(cell) and not name in FLAT: return false
	var base: float = main.ground_y(cell.x + 0.5, cell.y + 0.5)
	var c := Vector3(cell.x + 0.5, base, cell.y + 0.5)
	var style := "default"
	var piece := name
	for s in STYLES:
		if name.begins_with(s + " "):
			style = s.to_lower()
			piece = name.trim_prefix(s + " ")
	if name == "INTERIOR WALL": piece = "WALL"
	var tex := "res://assets/house/%s_%s.png" % [style, piece.to_lower()]
	match piece:
		"WALL", "WINDOW":
			_box(c + Vector3(0, WALL_H * 0.5, 0), Vector3(1, WALL_H, 1), _mat("res://assets/house/house_window1.png" if piece == "WINDOW" else tex), self)
			_solid(c + Vector3(0, WALL_H * 0.5, 0), Vector3(1, WALL_H, 1))
		"DOOR":
			# A door in its frame: walk through.
			_box(c + Vector3(0, WALL_H * 0.5, 0), Vector3(1, WALL_H, 0.15), _mat(tex), self)
			_box(c + Vector3(0, WALL_H - 0.2, 0), Vector3(1, 0.4, 1), _mat("res://assets/house/%s_wall.png" % style), self)
		"ROOF":
			_box(c + Vector3(0, WALL_H + 0.2, 0), Vector3(1.02, 0.4, 1.02), _mat("res://assets/house/%s_roof.png" % style), roofs)
		_:
			if name in FLAT:
				var q := PlaneMesh.new()
				q.size = Vector2(1, 1)
				var mi := MeshInstance3D.new()
				mi.mesh = q
				mi.material_override = _mat("res://assets/house/%s.png" % ("house5_floor1" if name == "FLOOR" else "house_carpet1"))
				mi.position = c + Vector3(0, 0.03, 0)
				add_child(mi)
				return true
			var t: Texture2D = load("res://assets/house/%s.png" % FURNITURE[name])
			var quad := QuadMesh.new()
			quad.size = Vector2(t.get_width(), t.get_height()) * Flora.PX
			quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
			var mi := MeshInstance3D.new()
			mi.mesh = quad
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/sprite.gdshader")
			m.set_shader_parameter("tex", t)
			mi.material_override = m
			mi.position = c + (Vector3(0, WALL_H + 0.4, 0) if name == "CHIMNEY" else Vector3.ZERO)
			add_child(mi)
			if name in ["BED", "SHELF", "TABLE", "VANITY", "VANITY 2", "DRESSER", "COUCH", "COUCH 2", "COUCH 3", "COUCH 4", "COUCH 5"]:
				_solid(c + Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 0.9))
	cells[cell] = name
	return true

## A box whose art repeats once per metre across and every 1.2 m up
## (BoxMesh squeezes one picture over all six faces, which looked stripy).
## Sides are surface 0; top and bottom surface 1 (a plain dark cap, so
## wall tops don't repeat the wall art).
static var cap: StandardMaterial3D

static func cube(size: Vector3) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var sides := SurfaceTool.new()
	var tops := SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	tops.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	# normal, right, up for each face
	for f in [[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
			[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
			[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK]]:
		var n: Vector3 = f[0]
		var r: Vector3 = f[1]
		var u: Vector3 = f[2]
		var c := n * h
		var rw := absf(r.dot(size))
		var uh := absf(u.dot(size))
		var vs := 1.2 if absf(n.y) < 0.5 else 1.0
		var pts := [c - r * rw * 0.5 - u * uh * 0.5, c + r * rw * 0.5 - u * uh * 0.5, c + r * rw * 0.5 + u * uh * 0.5, c - r * rw * 0.5 + u * uh * 0.5]
		var uvs := [Vector2(0, uh / vs), Vector2(rw, uh / vs), Vector2(rw, 0), Vector2(0, 0)]
		var st: SurfaceTool = sides if absf(n.y) < 0.5 else tops
		for q in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.set_uv(uvs[q])
			st.add_vertex(pts[q])
	sides.commit(mesh)
	tops.commit(mesh)
	return mesh

static func capped(mi: MeshInstance3D, m: Material, roof := false) -> void:
	mi.material_override = null
	mi.set_surface_override_material(0, m)
	if cap == null:
		cap = StandardMaterial3D.new()
		cap.albedo_color = Color(0.2, 0.18, 0.22)
		cap.roughness = 1.0
	mi.set_surface_override_material(1, m if roof else cap)

func _box(at: Vector3, size: Vector3, m: Material, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = cube(size)
	capped(mi, m, parent == roofs)
	mi.position = at
	parent.add_child(mi)

func _solid(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.position = at
	body.add_child(cs)
	add_child(body)

func _process(_d: float) -> void:
	if main == null or main.player == null: return
	var p: Vector3 = main.player.global_position
	var inside := false
	for dz in range(-1, 1):
		var k := Vector2i(floori(p.x), floori(p.z) + dz)
		if cells.has(k) and String(cells[k]).ends_with("ROOF"): inside = true
	roofs.visible = not inside
