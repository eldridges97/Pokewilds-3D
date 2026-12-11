class_name Player
extends CharacterBody3D
## Walks freely; terrace faces are too steep to climb, ramps are not.

const SPEED := 5.0
const RUN := 8.5
const GRAVITY := 25.0

var stick := Vector2.ZERO        # from the touch pad, -1..1
var pad_run := false             # the pad's X button
var speed_mult := 1.0            # debug: fast walk
var noclip := false              # debug: walk through walls (stays on the ground)
var flying := false              # debug: fly over land and sea, 4 m up
var facing := 0                  # 0 down 1 up 2 left 3 right
var anim_time := 0.0
var sprite: MeshInstance3D
var mat: ShaderMaterial
var gen: IslandGen
var can_surf := false     # a team member knows Surf
var surfing := false
var riding := false       # Ride: faster on land
const WADE_MAX := 0.6   # deeper water stops you (Surf comes later)

func _ready() -> void:
	floor_max_angle = deg_to_rad(42.0)
	floor_snap_length = 0.6
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.1
	shape.shape = cap
	shape.position.y = 0.55
	add_child(shape)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.5)
	quad.center_offset = Vector3(0, 0.75, 0)
	sprite = MeshInstance3D.new()
	sprite.mesh = quad
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/actor.gdshader")
	mat.set_shader_parameter("tex", load("res://assets/player.png"))
	sprite.material_override = mat
	add_child(sprite)

func _physics_process(delta: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_physical_key_pressed(KEY_A): dir.x -= 1
	if Input.is_physical_key_pressed(KEY_D): dir.x += 1
	if Input.is_physical_key_pressed(KEY_W): dir.y -= 1
	if Input.is_physical_key_pressed(KEY_S): dir.y += 1
	if stick.length() > 0.15: dir = stick
	dir = dir.limit_length(1.0)
	var running: bool = Input.is_physical_key_pressed(KEY_SHIFT) or pad_run or (Options.get_value("auto_run") and dir.length() > 0.1)
	var speed := (RUN if running else SPEED) * speed_mult
	if riding: speed *= 1.6
	if flying:
		global_position.x += dir.x * speed * 1.6 * delta
		global_position.z += dir.y * speed * 1.6 * delta
		var below := 0.0
		if gen != null and global_position.x >= 0 and global_position.z >= 0 and global_position.x <= IslandGen.SIZE - 1 and global_position.z <= IslandGen.SIZE - 1:
			below = maxf(gen.height_at(global_position.x, global_position.z), 0.0)
		global_position.y = lerpf(global_position.y, below + 4.0, minf(1.0, delta * 4.0))
		velocity = Vector3.ZERO
		surfing = false
		_animate(dir, running, delta)
		return
	if noclip:
		global_position.x += dir.x * speed * delta
		global_position.z += dir.y * speed * delta
		global_position.y = (gen.height_at(global_position.x, global_position.z) if gen != null else 0.0) + 0.1
		velocity = Vector3.ZERO
		_animate(dir, running, delta)
		return
	# Surf: float on deep water (never on lava or past the map's edge).
	if gen != null and can_surf:
		var ahead := global_position + Vector3(dir.x, 0, dir.y) * 0.6
		var d := gen.water_depth(ahead.x, ahead.z)
		var here := gen.water_depth(global_position.x, global_position.z)
		if surfing or (d > WADE_MAX and d < 90.0):
			if d >= 90.0: dir = Vector2.ZERO
			global_position.x += dir.x * SPEED * 1.2 * delta
			global_position.z += dir.y * SPEED * 1.2 * delta
			here = gen.water_depth(global_position.x, global_position.z)
			surfing = here > 0.3
			global_position.y = gen.height_at(global_position.x, global_position.z) + here - 0.35 if surfing else gen.height_at(global_position.x, global_position.z) + 0.1
			velocity = Vector3.ZERO
			_animate(dir, false, delta)
			return
	# Wading slows you down.
	if gen != null and gen.water_depth(global_position.x, global_position.z) > 0.15:
		speed *= 0.55
	velocity.x = dir.x * speed
	velocity.z = dir.y * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	var before := global_position
	move_and_slide()
	# Keep out of deep water: undo the move, then try each axis alone so the
	# player slides along the shore.
	# (Each try sits on the ground at its own spot; keeping the moved height
	# while stepping back sideways put the player inside a cliff, and they
	# fell through the island.)
	if gen != null and gen.water_depth(global_position.x, global_position.z) > WADE_MAX:
		var after := global_position
		var tries := [Vector2(after.x, before.z), Vector2(before.x, after.z), Vector2(before.x, before.z)]
		for t in tries:
			if gen.water_depth(t.x, t.y) <= WADE_MAX or t == tries[2]:
				var y := before.y if t == tries[2] else maxf(before.y, gen.height_at(t.x, t.y))
				global_position = Vector3(t.x, y, t.y)
				velocity = Vector3.ZERO
				break
	# Safety net: never below the ground (rejoin the surface right here).
	if gen != null:
		var ground := gen.height_at(global_position.x, global_position.z)
		if global_position.y < ground - 0.12:
			global_position.y = ground + 0.02
			velocity.y = 0.0
	_animate(dir, running, delta)

func _animate(dir: Vector2, running: bool, delta: float) -> void:
	var moving := dir.length() > 0.1
	if moving:
		if absf(dir.x) > absf(dir.y): facing = 2 if dir.x < 0 else 3
		else: facing = 1 if dir.y < 0 else 0
		anim_time += delta * (1.6 if running else 1.0)
	else:
		anim_time = 0.0
	var step := int(anim_time / 0.16) % 2 == 1
	var frame := facing + (4 if step else 0)
	mat.set_shader_parameter("frame", frame)
	mat.set_shader_parameter("flip", 1.0 if step and facing < 2 and int(anim_time / 0.32) % 2 == 1 else 0.0)
