class_name Cave
extends RefCounted
## A cave behind a cliff mouth: winding cellular-automaton chambers built as
## blocks (floor, rock walls in the island's cliff strip, low walls on the
## camera side so they never hide you), boulders and stalagmites, crystals
## glowing in the far end. Built far from the island; the lit entrance at
## the bottom leads back out.

const W := 44
const H := 36
const ORIGIN := Vector3(1000, 0, 1000)
const WALL := 3.2
const LOW := 0.7
const PX := 1.5 / 16.0

var root: Node3D
var entry: Vector3      # where you appear
var exit_z: float       # walk below this and you leave (inside the lit exit tile; the wall row behind it stops the player at H - 1.3)
var open_cells: PackedByteArray
var pedestal := Vector3.ZERO

func blocked(x: float, z: float) -> bool:
	var i := int(x - ORIGIN.x)
	var j := int(z - ORIGIN.z)
	if i < 0 or j < 0 or i >= W or j >= H: return true
	return open_cells[j * W + i] == 0

func _init(seed_value: int, strip: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var open := PackedByteArray()
	open.resize(W * H)
	for k in W * H:
		var i := k % W
		var j := k / W
		open[k] = 1 if i > 1 and j > 1 and i < W - 2 and j < H - 2 and rng.randf() > 0.44 else 0
	for pass_i in 5:
		var next := open.duplicate()
		for j in range(1, H - 1):
			for i in range(1, W - 1):
				var n := 0
				for dj in range(-1, 2):
					for di in range(-1, 2):
						if open[(j + dj) * W + i + di] == 0: n += 1
				next[j * W + i] = 0 if n >= 5 else 1
		open = next
	# A passage up from the entrance so the start always opens out.
	var ex := W / 2
	for j in range(H - 8, H - 1):
		for i in range(ex - 1, ex + 1):
			open[j * W + i] = 1
	# Keep only what you can reach from the entrance.
	var dist := PackedInt32Array()
	dist.resize(W * H)
	dist.fill(-1)
	var queue: Array[int] = [(H - 2) * W + ex]
	dist[queue[0]] = 0
	var far := queue[0]
	while not queue.is_empty():
		var k: int = queue.pop_front()
		for d in [1, -1, W, -W]:
			var q: int = k + d
			if q >= 0 and q < W * H and open[q] == 1 and dist[q] < 0:
				dist[q] = dist[k] + 1
				if dist[q] > dist[far]: far = q
				queue.append(q)
	var height := PackedFloat32Array()
	height.resize(W * H)
	for k in W * H:
		if dist[k] < 0: open[k] = 0
	for k in W * H:
		if open[k] == 1: continue
		# Walls with open floor just north of them face the camera: keep them low.
		var low := false
		var i := k % W
		var j := k / W
		for dj in range(1, 5):
			if j - dj >= 0 and open[(j - dj) * W + i] == 1: low = true
		height[k] = LOW if low else WALL
	open_cells = open
	root = Node3D.new()
	root.position = ORIGIN
	root.add_child(_mesh(open, height, strip, ex, rng))
	root.add_child(_bodies(open, height))
	_decor(open, dist, dist[far], rng, far)
	entry = ORIGIN + Vector3(ex + 0.5, 0.1, H - 3.0)
	exit_z = ORIGIN.z + H - 1.6

func _mesh(open: PackedByteArray, height: PackedFloat32Array, strip: int, ex: int, rng: RandomNumberGenerator) -> MeshInstance3D:
	var floors := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
	var walls := SurfaceTool.new()
	var tops := SurfaceTool.new()
	for st in floors + [walls, tops]: st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v0 := strip * 40.0 / 320.0
	var v1 := (strip * 40.0 + 40.0) / 320.0
	for j in H:
		for i in W:
			var k := j * W + i
			var y := height[k]
			var st: SurfaceTool = tops if y > 0.0 else floors[2 if (i == ex and j == H - 2) else (1 if rng.randf() < 0.2 else 0)]
			_quad(st, Vector3(i, y, j), Vector3(i + 1, y, j), Vector3(i + 1, y, j + 1), Vector3(i, y, j + 1), Vector2(0, 0), Vector2(1, 1))
			# Side faces up to each higher neighbour.
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ni: int = i + d.x
				var nj: int = j + d.y
				var nh := WALL if ni < 0 or nj < 0 or ni >= W or nj >= H else height[nj * W + ni]
				if nh <= y: continue
				var a: Vector3
				var b: Vector3
				if d.x == 1: a = Vector3(i + 1, 0, j + 1); b = Vector3(i + 1, 0, j)
				elif d.x == -1: a = Vector3(i, 0, j); b = Vector3(i, 0, j + 1)
				elif d.y == 1: a = Vector3(i, 0, j + 1); b = Vector3(i + 1, 0, j + 1)
				else: a = Vector3(i + 1, 0, j); b = Vector3(i, 0, j)
				var u := float(i + j) * 16.0 / 128.0
				var vt := v0 + (v1 - v0) * (1.0 - (nh - y) / WALL) if nh < WALL else v0
				_quad(walls, a + Vector3(0, nh, 0), b + Vector3(0, nh, 0), b + Vector3(0, y, 0), a + Vector3(0, y, 0), Vector2(u, vt), Vector2(u + 0.125, v1))
	var mesh := ArrayMesh.new()
	var mats := [_mat("res://assets/cave/cave1_floor1.png"), _mat("res://assets/cave/cave1_floor2.png"), _mat("res://assets/cave/cave1_entrance1.png"),
		_mat("res://assets/cliff_strips.png"), null]
	var top := _mat("res://assets/cave/cave1_floor2.png")
	top.albedo_color = Color(0.3, 0.26, 0.27)
	top.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats[4] = top
	var list := floors + [walls, tops]
	for n in list.size():
		var st: SurfaceTool = list[n]
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[n])
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv0: Vector2, uv1: Vector2) -> void:
	var uvs := [uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)]
	var pts := [a, b, c, d]
	for n in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uvs[n])
		st.add_vertex(pts[n])

static func _mat(path: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m

func _bodies(open: PackedByteArray, height: PackedFloat32Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	var ground := CollisionShape3D.new()
	var plane := WorldBoundaryShape3D.new()
	ground.shape = plane
	body.add_child(ground)
	for k in W * H:
		if open[k] == 1: continue
		var i := k % W
		var j := k / W
		var edge := false
		for d in [1, -1, W, -W]:
			var q: int = k + d
			if q >= 0 and q < W * H and open[q] == 1: edge = true
		if not edge: continue
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1, 4, 1)
		cs.shape = box
		cs.position = Vector3(i + 0.5, 2, j + 0.5)
		body.add_child(cs)
	return body

func _decor(open: PackedByteArray, dist: PackedInt32Array, far: int, rng: RandomNumberGenerator, far_cell: int) -> void:
	var spots := {}
	var solid: Array[Vector3] = []
	var lights := 0
	for k in W * H:
		if open[k] == 0 or dist[k] < 6: continue
		var p := Vector3(k % W + 0.5 + rng.randf_range(-0.2, 0.2), 0, k / W + 0.5 + rng.randf_range(-0.2, 0.2))
		var deep := dist[k] > far * 0.6
		var r := rng.randf()
		var name := ""
		if deep and r < 0.06:
			name = ["cave_crystal_purple", "cave_crystal_green", "cave_crystal_red", "cave_crystal_yellow"][rng.randi() % 4]
			if lights < 8 and rng.randf() < 0.5:
				var l := OmniLight3D.new()
				l.light_color = {"cave_crystal_purple": Color(0.8, 0.5, 1), "cave_crystal_green": Color(0.5, 1, 0.6),
					"cave_crystal_red": Color(1, 0.45, 0.4), "cave_crystal_yellow": Color(1, 0.9, 0.4)}[name]
				l.omni_range = 4.0
				l.light_energy = 1.2
				l.position = p + Vector3(0, 0.6, 0)
				root.add_child(l)
				lights += 1
		elif r < 0.04: name = "cave_boulder1" if rng.randf() < 0.5 else "cave_boulder2"
		elif r < 0.07: name = "cave_rocks1"
		elif r < 0.09: name = "cave_stalagmite1" if rng.randf() < 0.5 else "cave_stalagmite2"
		elif r < 0.1: name = "cave_spike1"
		if name == "": continue
		if not spots.has(name): spots[name] = []
		spots[name].append(p)
		if name != "cave_rocks1": solid.append(p)
	# The Regi pedestal at the far end.
	pedestal = ORIGIN + Vector3(far_cell % W + 0.5, 0, far_cell / W + 0.5)
	spots["cave1_regipedistal1"] = [pedestal - ORIGIN]
	for name in spots:
		Flora._batch(root, "cave:" + name, spots[name], rng)
	var body := StaticBody3D.new()
	for p in solid:
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.35
		cyl.height = 2.0
		cs.shape = cyl
		cs.position = p + Vector3(0, 1, 0)
		body.add_child(cs)
	root.add_child(body)
