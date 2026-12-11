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
var pad: TouchPad
var task_id := -1
var built_chunks: Array = []
var built_water: Array = []
var built_lava: Array = []
var sea_plane: MeshInstance3D
var tide_time := 0.0
var sea_mat: ShaderMaterial
var gen_ms := 0
var seed_value := 0
var type_index := -1
var zoom := 1.0
var sun: DirectionalLight3D
var env_e: Environment
var ui_layer: CanvasLayer
var clock: WorldClock
var survival: Survival
var party: Party
var wild: Wild
var battle: Battle
var menu: GameMenu
var audio: AudioStreamPlayer
var map_tex: ImageTexture
var minimap: TextureRect
var mini_atlas: AtlasTexture
var waypoints: Array = []
var features: Features
var cave: Cave
var cave_cool := 0.0
var cave_door := Vector3.ZERO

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
	env_e = e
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
	sea_plane = water
	if OS.get_environment("PW3D_NOSEA") != "": water.visible = false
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
	clock = WorldClock.new()
	add_child(clock)
	clock.setup(env_e, sun, player)
	survival = Survival.new()
	add_child(survival)
	survival.setup(ui_layer, self)
	party = Party.new()
	add_child(party)
	party.setup(ui_layer, self)
	wild = Wild.new()
	wild.main = self
	add_child(wild)
	battle = Battle.new()
	add_child(battle)
	battle.setup(self)
	features = Features.new()
	features.main = self
	add_child(features)
	menu = GameMenu.new()
	add_child(menu)
	menu.setup(self)
	audio = AudioStreamPlayer.new()
	add_child(audio)
	minimap = TextureRect.new()
	minimap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	minimap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.position = Vector2(-420, 10)
	minimap.size = Vector2(180, 180)
	mini_atlas = AtlasTexture.new()
	minimap.texture = mini_atlas
	var dot := ColorRect.new()
	dot.color = Color(1, 0.25, 0.25)
	dot.size = Vector2(8, 8)
	dot.position = Vector2(86, 86)
	minimap.add_child(dot)
	ui_layer.add_child(minimap)
	apply_options()
	if OS.get_environment("PW3D_SHOT") == "": party.choose_starter(ui_layer)
	else:
		party.team.append(BattleEngine.make_pokemon("charmander", 8))
		survival.bag["POKE BALL"] = 10
	seed_value = int(Time.get_unix_time_from_system()) % 100000
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: seed_value = int(args[0])
	_start(args[1] if args.size() >= 2 else "")

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_layer = layer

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
	btn.position = Vector2(-620, 10)
	btn.size = Vector2(185, 56)
	btn.pressed.connect(func(): seed_value += 1; _start(""))
	layer.add_child(btn)
	# The old build's gamepad, above the menu (layer 4) so B and Start work there.
	var pad_layer := CanvasLayer.new()
	pad_layer.layer = 6
	add_child(pad_layer)
	pad = TouchPad.new()
	pad.main = self
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad_layer.add_child(pad)

const ZOOM_MIN := 0.45
const ZOOM_MAX := 2.8

func _set_zoom(z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: _set_zoom(zoom * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: _set_zoom(zoom * 1.1)
	elif event is InputEventMagnifyGesture:
		_set_zoom(zoom / event.factor)

func _start(t: String) -> void:
	if task_id >= 0: return
	if world_root != null: world_root.queue_free()
	if cave != null: _leave_cave(false)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	status.text = "Generating island..."
	var start := Time.get_ticks_msec()
	gen = IslandGen.new()
	built_chunks.clear()
	built_water.clear()
	built_lava.clear()
	var g := gen
	var s := seed_value
	task_id = WorkerThreadPool.add_task(func():
		g.generate(s, t)
		var n := IslandGen.SIZE / TerrainBuilder.CHUNK
		for cj in n:
			for ci in n:
				built_chunks.append(TerrainBuilder.chunk_arrays(g, ci, cj))
				built_water.append(TerrainBuilder.water_arrays(g, ci, cj))
				built_lava.append(TerrainBuilder.water_arrays(g, ci, cj, true))
		gen_ms = Time.get_ticks_msec() - start)

func _process(delta: float) -> void:
	if task_id >= 0 and WorkerThreadPool.is_task_completed(task_id):
		WorkerThreadPool.wait_for_task_completion(task_id)
		task_id = -1
		_build_world()
	player.stick = pad.value
	player.pad_run = pad.run
	_cave_check(delta)
	# Tide: the sea rises and falls 0.5 m over three minutes.
	tide_time += delta
	var tide := 0.25 * sin(tide_time * TAU / 180.0)
	if gen != null: gen.tide = tide
	sea_plane.position.y = tide
	sea_mat.set_shader_parameter("tide", tide)
	if camera != null and player != null:
		var off := CAM_OFFSET * zoom
		var target := player.global_position + off
		camera.global_position = camera.global_position.lerp(target, minf(1.0, delta * 8.0))
		camera.look_at(camera.global_position - off + Vector3(0, 0.6, 0))
		sun.directional_shadow_max_distance = 45.0 * maxf(1.0, zoom)
	info.text = ("%d fps   " % Engine.get_frames_per_second() if Options.get_value("fps_counter") or OS.get_environment("PW3D_SHOT") != "" else "") + 		"%s island %d   %s%s" % [gen.type if gen else "", seed_value, clock.label(), "   cave" if cave != null else ""]
	if map_tex != null and minimap.visible:
		var pp := player.global_position if cave == null else cave_door
		mini_atlas.region = Rect2(pp.x - 24, pp.z - 24, 48, 48)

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
	kinds.resize(IslandGen.SIZE * IslandGen.SIZE * 4)
	for k in IslandGen.SIZE * IslandGen.SIZE:
		kinds[k * 4] = gen.ground_id[k]
		kinds[k * 4 + 1] = gen.strip_id[k]
		kinds[k * 4 + 2] = int(clampf(gen.temp[k], 0.0, 1.0) * 255.0)
		kinds[k * 4 + 3] = 255
	mat.set_shader_parameter("kind_map", ImageTexture.create_from_image(
		Image.create_from_data(IslandGen.SIZE, IslandGen.SIZE, false, Image.FORMAT_RGBA8, kinds)))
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
	var lava := ShaderMaterial.new()
	lava.shader = load("res://shaders/lava.gdshader")
	lava.set_shader_parameter("ground", ground_tex)
	lava.set_shader_parameter("size", float(IslandGen.SIZE))
	for arrays in built_lava:
		if arrays.is_empty(): continue
		var lmesh := ArrayMesh.new()
		lmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var lmi := MeshInstance3D.new()
		lmi.mesh = lmesh
		lmi.material_override = lava
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(lmi)
	print("Lava meshes %d" % world_root.get_children().filter(func(n): return n is MeshInstance3D and n.material_override == lava).size())
	built_lava.clear()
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
	var flora := Flora.place(gen, world_root, seed_value)
	print("Flora %d" % flora)
	clock.island(gen)
	map_tex = MapView.build(gen)
	mini_atlas.atlas = map_tex
	waypoints.clear()
	survival.reset_world(world_root)
	survival.again.visible = false
	wild.reset(world_root)
	party.changed()
	# Cave mouths against the cliff foot.
	var mouths: Array = []
	for c in gen.caves: mouths.append(Vector3(c.x + 0.5, gen.heights[c.y * IslandGen.SIZE + c.x], c.y + 0.1))
	if not mouths.is_empty(): Flora._batch(world_root, "cave:cave_mouth1", mouths, RandomNumberGenerator.new())
	print("Caves %d" % mouths.size())
	var sp := gen.spawn
	if OS.get_environment("PW3D_AT") != "":
		var at := OS.get_environment("PW3D_AT").split(",")
		sp = Vector2(float(at[0]), float(at[1]))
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

func CraftingData_REGI() -> Dictionary:
	return preload("res://scripts/crafting_data.gd").REGI_RECIPES[1]

func apply_options() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, Options.get_value("sound") / 100.0)))
	audio.volume_db = linear_to_db(maxf(0.001, Options.get_value("cries") / 100.0))
	minimap.visible = Options.get_value("minimap")
	Engine.time_scale = Options.get_value("game_speed")
	info.visible = true

func cry(species: String) -> void:
	var path := "res://assets/cries/%s.ogg" % PokemonData.canonical_species(species)
	if ResourceLoader.exists(path):
		audio.stream = load(path)
		audio.play()

func sfx(name: String) -> void:
	var path := "res://assets/sounds/%s.ogg" % name
	if ResourceLoader.exists(path):
		var p := AudioStreamPlayer.new()
		p.stream = load(path)
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)

func blackout() -> void:
	if cave != null: _leave_cave(false)
	var sp := gen.spawn
	player.gen = gen
	player.global_position = Vector3(sp.x, gen.height_at(sp.x, sp.y) + 0.3, sp.y)

func ground_y(x: float, z: float) -> float:
	return 0.0 if cave != null else gen.height_at(x, z)

func _cave_check(delta: float) -> void:
	cave_cool -= delta
	if gen == null or player.process_mode == Node.PROCESS_MODE_DISABLED: return
	var p := player.global_position
	if cave != null:
		if p.z > cave.exit_z and cave_cool <= 0.0: _leave_cave(true)
		return
	if cave_cool > 0.0: return
	for n in gen.caves.size():
		var c: Vector2i = gen.caves[n]
		if Vector2(p.x - c.x - 0.5, p.z - c.y - 0.3).length() < 0.6:
			_enter_cave(n)
			return

func _enter_cave(n: int) -> void:
	var c: Vector2i = gen.caves[n]
	var strip: int = gen.strip_id[c.y * IslandGen.SIZE + c.x]
	cave = Cave.new(seed_value * 7 + n, strip if strip in [3, 6] else 7)
	add_child(cave.root)
	cave_door = Vector3(c.x + 0.5, gen.heights[c.y * IslandGen.SIZE + c.x] + 0.2, c.y + 1.2)
	world_root.visible = false
	sea_plane.visible = false
	player.gen = null
	player.global_position = cave.entry
	camera.global_position = player.global_position + CAM_OFFSET * zoom
	clock.in_cave = true
	cave_cool = 1.0
	wild.reset(cave.root)
	survival.stations.append(["PEDESTAL", cave.pedestal])

func _leave_cave(back: bool) -> void:
	cave.root.queue_free()
	cave = null
	survival.stations = survival.stations.filter(func(s): return s[0] != "PEDESTAL")
	if world_root != null: wild.reset(world_root)
	clock.in_cave = false
	sea_plane.visible = true
	if world_root != null: world_root.visible = true
	if back:
		player.gen = gen
		player.global_position = cave_door
		camera.global_position = player.global_position + CAM_OFFSET * zoom
	cave_cool = 1.5

## Test hook: PW3D_SHOT=<prefix> saves screenshots after the island is built
## (at the spawn, at a cliff, and an overview), then quits.
func _shot_run() -> void:
	var prefix := OS.get_environment("PW3D_SHOT")
	for f in 40: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(prefix + "_spawn.png")
	if OS.get_environment("PW3D_TEST") != "":
		# Pad: hold the stick right with one finger, tap A and RB with others.
		var from := player.global_position
		var z0 := zoom
		var tch := func(i: int, at: Vector2, down: bool):
			var ev := InputEventScreenTouch.new()
			ev.index = i; ev.position = at; ev.pressed = down
			Input.parse_input_event(ev)
		var sr := pad.rect_of("LeftStick")
		tch.call(0, sr.get_center() + Vector2(sr.size.x * 0.45, 0), true)
		for f in 20: await get_tree().process_frame
		tch.call(1, pad.rect_of("A").get_center(), true)
		for f in 5: await get_tree().process_frame
		tch.call(1, pad.rect_of("A").get_center(), false)
		tch.call(2, pad.rect_of("R1").get_center(), true)
		for f in 5: await get_tree().process_frame
		tch.call(2, pad.rect_of("R1").get_center(), false)
		for f in 20: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_pad.png")
		tch.call(0, sr.get_center(), false)
		print("TEST pad moved x ", snappedf(player.global_position.x - from.x, 0.1), " zoom ", z0, "->", zoom, " stick ", pad.value)
		# Gather: stand by the nearest few objects and act on them.
		var got := 0
		for n in 12:
			if Flora.objects.is_empty(): break
			var best: Array = Flora.objects[0]
			for o in Flora.objects:
				if o[1].distance_to(player.global_position) < best[1].distance_to(player.global_position) and not o[0].begins_with("petals"): best = o
			player.global_position = best[1] + Vector3(0, 0.3, -1.0)
			player.facing = 0
			survival.act()
			got += 1
		survival.bag["LOG"] = survival.bag.get("LOG", 0) + 4
		survival.bag["GRASS"] = survival.bag.get("GRASS", 0) + 3
		var by_name := func(n: String) -> Dictionary:
			for r in survival.recipes():
				if r.name == n: return r
			return {}
		survival.craft(by_name.call("CAMPFIRE"))
		survival.craft(by_name.call("TORCH"))
		survival.give("RED APRICORN", 2)
		survival.give("CHARCOAL", 2); survival.give("HARD STONE", 2)
		survival.craft(by_name.call("POKE BALL"))
		survival.craft(by_name.call("LEVEL BALL"))
		player.global_position += Vector3(1.5, 0, 0)
		survival.craft(by_name.call("KILN"))
		survival.give("METAL COAT", 1)
		survival.craft(by_name.call("GREAT BALL"))
		print("TEST recipes here ", survival.recipes().size(), " bag ", survival.bag, " stations ", survival.stations.size())
		survival.give("POTION", 1); survival.give("FIRE STONE", 1)
		party.team[0].hp = 3
		menu.pending_item = "POTION"; menu._use_on(0)
		print("TEST potion -> hp ", party.team[0].hp, " | ", status.text)
		var vul := BattleEngine.make_pokemon("vulpix", 10)
		party.team.append(vul)
		menu.pending_item = "FIRE STONE"; menu._use_on(1)
		print("TEST stone -> ", party.team[1].species, " | ", status.text)
		party.team.append(BattleEngine.make_pokemon("blastoise", 30)); party.changed()
		print("TEST field ", menu.field_moves(), " surf ", player.can_surf)
		# House: a ring of walls with a door, roofed over.
		survival.give("LOG", 60); survival.give("GRASS", 60)
		var house_at := player.global_position + Vector3(3, 0, 0)
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				var edge := absi(dx) == 2 or absi(dz) == 2
				var piece := "DOOR" if dx == 0 and dz == 2 else ("WALL" if edge else "")
				if piece != "": survival.houses.place(piece, house_at + Vector3(dx, 0, dz))
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				survival.houses.cells.erase(Vector2i(floori(house_at.x + dx), floori(house_at.z + dz)))
				survival.houses.place("ROOF", house_at + Vector3(dx, 0, dz))
		survival.houses.place("BED", house_at + Vector3(-1, 0, -1))
		print("TEST house cells ", survival.houses.cells.size())
		camera.global_position = player.global_position + CAM_OFFSET
		for f in 10: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_house.png")
		var legends := 0
		for n in 3000:
			if features.legend_for(player.global_position.x, player.global_position.z) != "": legends += 1
		print("TEST legend rolls hit ", legends, "/3000 biome ", features.biome_at(player.global_position.x, player.global_position.z))
		survival.give("HELIX FOSSIL")
		features.revive("HELIX FOSSIL")
		print("TEST fossil ", status.text)
		party.team.append(BattleEngine.make_pokemon("diglett", 10)); party.changed()
		features.dig(player.global_position)
		print("TEST dig ", status.text)
		survival.give("MIRACLE SEED")
		features.plant("MIRACLE SEED", player.global_position + Vector3(-2, 0, 0))
		print("TEST saplings ", features.saplings.size())
		survival.give("HARD STONE", 47); survival.give("SPELL TAG")
		features.wake_regi(CraftingData_REGI())
		print("TEST regi battle ", battle.active, " ", battle.wild.get("species", ""))
		if battle.active: battle._end(false)
		menu.toggle()
		for t in [0, 5, 6]:
			menu.tabs.current_tab = t
			menu.refresh()
			for f in 6: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_menu%d.png" % t)
		menu.toggle()
		camera.global_position = player.global_position + CAM_OFFSET
		for f in 20: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_craft.png")
		if not gen.caves.is_empty():
			var c: Vector2i = gen.caves[0]
			player.global_position = Vector3(c.x + 0.5, gen.heights[c.y * IslandGen.SIZE + c.x] + 0.2, c.y + 1.5)
			camera.global_position = player.global_position + CAM_OFFSET
			for f in 20: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_mouth.png")
			_enter_cave(0)
			for f in 40: await get_tree().process_frame
			player.global_position += Vector3(0, 0, -5)
			camera.global_position = player.global_position + CAM_OFFSET
			for f in 20: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_cave.png")
			print("TEST cave y ", player.global_position)
			# Walk south out of the cave like a player would.
			for f in 30: await get_tree().process_frame
			Input.action_press("ui_down")
			for f in 600:
				await get_tree().process_frame
				if cave == null: break
			Input.action_release("ui_down")
			print("TEST walked out ", cave == null, " at ", player.global_position)
			if cave != null: _leave_cave(true)
		# Wild Pokémon around, then a battle: one attack and a ball.
		for f in 200: await get_tree().process_frame
		print("TEST wild ", wild.mons.size(), " ", wild.mons.map(func(m): return "%s L%d" % [m.record.species, m.record.level]))
		var near := player.global_position
		if not wild.mons.is_empty():
			var m: MonActor = wild.mons[0]
			player.global_position = m.position + Vector3(0, 0.2, 3)
			camera.global_position = player.global_position + CAM_OFFSET
			for f in 15: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_wild.png")
			wild.mons.erase(m)
			battle.start(m.record, m)
			for f in 10: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_battle.png")
			await battle._fight(battle.lead.moves[0])
			print("TEST after fight: wild hp ", battle.wild.hp, " lead hp ", battle.lead.hp, " active ", battle.active)
			if battle.active: await battle._ball()
			print("TEST team ", party.team.map(func(p): return "%s L%d %d/%d" % [p.species, p.level, p.hp, p.max_hp]), " balls ", survival.bag.get("POKE BALL"))
		player.process_mode = Node.PROCESS_MODE_DISABLED
		set_process(false)
		get_tree().quit()
		return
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
