extends Node3D
## Prototype: one generated island with real height, a 3/4 camera, a
## billboard player, touch stick and an FPS readout.

const CAM_OFFSET := Vector3(0, 15.0, 13.0)
const CAM_FOV := 38.0

var gen: IslandGen
var player: Player
var camera: Camera3D
var world_root: Node3D
var info: Label
var status: Label
var stick: TouchStick
var task_id := -1
var built_chunks: Array = []
var built_water: Array = []
var sea_mat: ShaderMaterial
var gen_ms := 0
var seed_value := 0
var type_index := -1
var zoom := 1.0
var touches := {}
var pinch_from := 0.0
var sun: DirectionalLight3D

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.53, 0.78, 0.92)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.80, 0.90)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -30, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = CAM_FOV
	add_child(camera)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2000, 2000)
	water.mesh = plane
	sea_mat = ShaderMaterial.new()
	sea_mat.shader = load("res://shaders/water.gdshader")
	sea_mat.set_shader_parameter("size", float(IslandGen.SIZE))
	water.material_override = sea_mat
	water.position = Vector3(IslandGen.SIZE * 0.5, 0.0, IslandGen.SIZE * 0.5)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(player)
	_build_ui()
	seed_value = int(Time.get_unix_time_from_system()) % 100000
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: seed_value = int(args[0])
	_start(args[1] if args.size() >= 2 else "")

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	stick = TouchStick.new()
	stick.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(stick)
	info = Label.new()
	info.position = Vector2(12, 8)
	info.add_theme_font_size_override("font_size", 22)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	info.add_theme_constant_override("outline_size", 6)
	layer.add_child(info)
	status = Label.new()
	status.set_anchors_preset(Control.PRESET_CENTER)
	status.add_theme_font_size_override("font_size", 34)
	status.add_theme_color_override("font_outline_color", Color.BLACK)
	status.add_theme_constant_override("outline_size", 8)
	layer.add_child(status)
	var btn := Button.new()
	btn.text = "New island"
	btn.add_theme_font_size_override("font_size", 26)
	btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn.position = Vector2(-200, 10)
	btn.size = Vector2(185, 56)
	btn.pressed.connect(func(): seed_value += 1; _start(""))
	layer.add_child(btn)
	# Zoom: pinch with two fingers, the mouse wheel, or these buttons.
	for z in [["+", 0.8, 76], ["-", 1.25, 144]]:
		var zb := Button.new()
		zb.text = z[0]
		zb.add_theme_font_size_override("font_size", 34)
		zb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		zb.position = Vector2(-80, z[2])
		zb.size = Vector2(64, 60)
		var f: float = z[1]
		zb.pressed.connect(func(): _set_zoom(zoom * f))
		layer.add_child(zb)

const ZOOM_MIN := 0.45
const ZOOM_MAX := 2.8

func _set_zoom(z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: _set_zoom(zoom * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: _set_zoom(zoom * 1.1)
	elif event is InputEventScreenTouch:
		if event.pressed: touches[event.index] = event.position
		else: touches.erase(event.index)
		if touches.size() == 2:
			var p: Array = touches.values()
			pinch_from = (p[0] as Vector2).distance_to(p[1])
			stick.release()
	elif event is InputEventScreenDrag and touches.has(event.index):
		touches[event.index] = event.position
		if touches.size() == 2:
			var p: Array = touches.values()
			var d := (p[0] as Vector2).distance_to(p[1])
			if pinch_from > 10.0 and d > 10.0:
				_set_zoom(zoom * pinch_from / d)
			pinch_from = d
	elif event is InputEventMagnifyGesture:
		_set_zoom(zoom / event.factor)

func _start(t: String) -> void:
	if task_id >= 0: return
	if world_root != null: world_root.queue_free()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	status.text = "Generating island..."
	var start := Time.get_ticks_msec()
	gen = IslandGen.new()
	built_chunks.clear()
	built_water.clear()
	var g := gen
	var s := seed_value
	task_id = WorkerThreadPool.add_task(func():
		g.generate(s, t)
		var n := IslandGen.SIZE / TerrainBuilder.CHUNK
		for cj in n:
			for ci in n:
				built_chunks.append(TerrainBuilder.chunk_arrays(g, ci, cj))
				built_water.append(TerrainBuilder.water_arrays(g, ci, cj))
		gen_ms = Time.get_ticks_msec() - start)

func _process(delta: float) -> void:
	if task_id >= 0 and WorkerThreadPool.is_task_completed(task_id):
		WorkerThreadPool.wait_for_task_completion(task_id)
		task_id = -1
		_build_world()
	player.stick = stick.value
	if camera != null and player != null:
		var off := CAM_OFFSET * zoom
		var target := player.global_position + off
		camera.global_position = camera.global_position.lerp(target, minf(1.0, delta * 8.0))
		camera.look_at(camera.global_position - off + Vector3(0, 0.6, 0))
		sun.directional_shadow_max_distance = 45.0 * maxf(1.0, zoom)
	info.text = "%d fps   %s island, seed %d   %d lakes %d rivers   gen %d ms   draws %d" % [
		Engine.get_frames_per_second(), gen.type if gen else "", seed_value,
		gen.lake_count if gen else 0, gen.river_count if gen else 0, gen_ms,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]

func _build_world() -> void:
	var t0 := Time.get_ticks_msec()
	world_root = Node3D.new()
	add_child(world_root)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("ground_tex", _ground_layers())
	mat.set_shader_parameter("strips", load("res://assets/cliff_strips.png"))
	mat.set_shader_parameter("size", float(IslandGen.SIZE))
	var kinds := PackedByteArray()
	kinds.resize(IslandGen.SIZE * IslandGen.SIZE * 2)
	for k in IslandGen.SIZE * IslandGen.SIZE:
		kinds[k * 2] = gen.ground_id[k]
		kinds[k * 2 + 1] = gen.strip_id[k]
	mat.set_shader_parameter("kind_map", ImageTexture.create_from_image(
		Image.create_from_data(IslandGen.SIZE, IslandGen.SIZE, false, Image.FORMAT_RG8, kinds)))
	for arrays in built_chunks:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		world_root.add_child(mi)
	built_chunks.clear()
	# Ground height texture: the sea and lakes read their depth from it.
	var img := Image.create_from_data(IslandGen.SIZE, IslandGen.SIZE, false, Image.FORMAT_RF, gen.heights.to_byte_array())
	var ground_tex := ImageTexture.create_from_image(img)
	sea_mat.set_shader_parameter("ground", ground_tex)
	var inland := ShaderMaterial.new()
	inland.shader = load("res://shaders/water_inland.gdshader")
	inland.set_shader_parameter("ground", ground_tex)
	inland.set_shader_parameter("size", float(IslandGen.SIZE))
	for arrays in built_water:
		if arrays.is_empty(): continue
		var wmesh := ArrayMesh.new()
		wmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var wmi := MeshInstance3D.new()
		wmi.mesh = wmesh
		wmi.material_override = inland
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(wmi)
	built_water.clear()
	player.gen = gen
	# One height-map collider for the whole island (samples 1 m apart).
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = IslandGen.SIZE
	hm.map_depth = IslandGen.SIZE
	hm.map_data = gen.heights
	shape.shape = hm
	body.position = Vector3((IslandGen.SIZE - 1) * 0.5, 0, (IslandGen.SIZE - 1) * 0.5)
	body.add_child(shape)
	world_root.add_child(body)
	_place_trees()
	var sp := gen.spawn
	player.global_position = Vector3(sp.x, gen.height_at(sp.x, sp.y) + 0.3, sp.y)
	player.velocity = Vector3.ZERO
	camera.global_position = player.global_position + CAM_OFFSET
	player.process_mode = Node.PROCESS_MODE_INHERIT
	status.text = ""
	print("Island %s seed %d: gen %d ms, build %d ms" % [gen.type, seed_value, gen_ms, Time.get_ticks_msec() - t0])
	if OS.get_environment("PW3D_SHOT") != "":
		_shot_run()

var _layers: Texture2DArray

## The painted ground art, one 256 px layer each (128 px squares tiled 2x2).
func _ground_layers() -> Texture2DArray:
	if _layers != null: return _layers
	var images: Array[Image] = []
	var files := Array(DirAccess.get_files_at("res://assets/ground")).filter(func(f): return f.ends_with(".png") or f.ends_with(".png.import"))
	var names := {}
	for f in files: names[f.trim_suffix(".import")] = true
	var sorted := names.keys()
	sorted.sort()
	for f in sorted:
		var img: Image = (load("res://assets/ground/" + f) as Texture2D).get_image()
		if img.is_compressed(): img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		if img.get_width() < 256:
			var big := Image.create(256, 256, false, Image.FORMAT_RGBA8)
			for oy in range(0, 256, img.get_height()):
				for ox in range(0, 256, img.get_width()):
					big.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(ox, oy))
			img = big
		images.append(img)
	_layers = Texture2DArray.new()
	_layers.create_from_images(images)
	return _layers

func _place_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# kind: [texture, width, height] in metres (16 px = 1.5 m)
	var kinds := {"round": ["tree_round", 3.0, 4.6], "spruce": ["tree_spruce", 1.5, 3.0], "palm": ["tree_palm", 3.0, 3.75]}
	var spots := {"round": [], "spruce": [], "palm": []}
	var s := IslandGen.SIZE
	for j in range(2, s - 2):
		for i in range(2, s - 2):
			var k := j * s + i
			var ground := gen.ground_at(k)
			if ground == "": continue
			var chance: float = {"forest": 0.05, "grass": 0.008, "cold": 0.03, "desert": 0.002, "beach": 0.01}[ground]
			if rng.randf() >= chance: continue
			var h := gen.heights
			if absf(h[k + 1] - h[k - 1]) > 0.5 or absf(h[k + s] - h[k - s]) > 0.5: continue
			var kind := "spruce" if ground == "cold" else ("palm" if ground in ["beach", "desert"] or gen.temp[k] > 0.68 else "round")
			spots[kind].append(Vector3(i + rng.randf_range(-0.3, 0.3), h[k], j + rng.randf_range(-0.3, 0.3)))
	for kind in spots:
		var list: Array = spots[kind]
		if list.is_empty(): continue
		var quad := QuadMesh.new()
		quad.size = Vector2(kinds[kind][1], kinds[kind][2])
		quad.center_offset = Vector3(0, kinds[kind][2] * 0.5, 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = list.size()
		for n in list.size():
			var sc := rng.randf_range(0.9, 1.15)
			mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), list[n]))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/sprite.gdshader")
		m.set_shader_parameter("tex", load("res://assets/%s.png" % kinds[kind][0]))
		mmi.material_override = m
		world_root.add_child(mmi)
		# Trunks block the player.
		var body := StaticBody3D.new()
		for p in list:
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.35
			cyl.height = 2.0
			cs.shape = cyl
			cs.position = p + Vector3(0, 1.0, 0)
			body.add_child(cs)
		world_root.add_child(body)

## Test hook: PW3D_SHOT=<prefix> saves screenshots after the island is built
## (at the spawn, at a cliff, and an overview), then quits.
func _shot_run() -> void:
	var prefix := OS.get_environment("PW3D_SHOT")
	for f in 40: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(prefix + "_spawn.png")
	# Walk-free teleport to the steepest spot near the centre.
	var best := 0.0
	var at := gen.spawn
	var s := IslandGen.SIZE
	for j in range(40, s - 40, 3):
		for i in range(40, s - 40, 3):
			var k := j * s + i
			var d := absf(gen.heights[k + s] - gen.heights[k - s]) + absf(gen.heights[k + 1] - gen.heights[k - 1])
			if d > best and gen.heights[k] > 3.0:
				best = d
				at = Vector2(i, j)
	player.global_position = Vector3(at.x, gen.height_at(at.x, at.y + 3) + 0.2, at.y + 3)
	camera.global_position = player.global_position + CAM_OFFSET
	for f in 40: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(prefix + "_cliff.png")
	# A river: the steepest drop along any river cell (a waterfall if any).
	var fall := Vector2(-1, -1)
	var drop := 0.3
	for k in s * s:
		if gen.water_kind[k] != 3 or k + s >= s * s: continue
		var dd := absf(gen.water[k] - gen.water[k + s]) if gen.water_kind[k + s] == 3 else 0.0
		if dd > drop:
			drop = dd
			fall = Vector2(k % s, k / s)
	if fall.x < 0:
		for k in s * s:
			if gen.water_kind[k] == 3:
				fall = Vector2(k % s, k / s)
				break
	if fall.x >= 0:
		player.global_position = Vector3(fall.x + 3, gen.height_at(fall.x + 3, fall.y + 4) + 0.2, fall.y + 4)
		camera.global_position = player.global_position + CAM_OFFSET
		for f in 30: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_river.png")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	set_process(false)
	camera.global_position = Vector3(s * 0.5, 300, s * 0.5 + 260)
	camera.look_at(Vector3(s * 0.5, 0, s * 0.5))
	camera.far = 1000
	for f in 20: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(prefix + "_overview.png")
	get_tree().quit()
