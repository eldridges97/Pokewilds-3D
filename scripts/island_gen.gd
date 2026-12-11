class_name IslandGen
extends RefCounted
## Island as data: a height map in metres and a ground colour per sample.
## No tiles. Shape, climate and type biases follow the old 2D generator
## (island_noise_generator.gd _build_fields); terraces are new.

const SIZE := 256          # samples per side, 1 m apart
const LEVEL_H := 2.0       # metres per terrace level
const CLIFF_W := 0.5       # horizontal width of a cliff face, metres
const LEVELS := 5.0        # height scale: raw height 1.0 = this many levels
const SHORE_Y := 0.35      # flat lowland height above the sea

const TYPES := ["classic", "volcanic", "frozen", "desert", "jungle", "lakeland"]
const TEMP_BIAS := {"frozen": -0.35, "desert": 0.20, "jungle": 0.15, "volcanic": 0.10}
const MOIST_BIAS := {"desert": -0.15, "jungle": 0.20, "lakeland": 0.15, "volcanic": -0.05}

var seed_value := 0
var type := "classic"
var heights := PackedFloat32Array()   # y in metres, SIZE * SIZE (collision)
const FINE := 2                       # render samples per metre
const FS := (SIZE - 1) * FINE + 1
var fine_heights := PackedFloat32Array()
var fine_colors := PackedColorArray()
var grads := PackedFloat32Array()
var colors := PackedColorArray()      # ground colour per sample
var levels := PackedFloat32Array()    # raw height in levels (before terracing)
var temp := PackedFloat32Array()
var moist := PackedFloat32Array()
var spawn := Vector2.ZERO

func _noise(offset: int, frequency: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value + offset * 7919
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n

func generate(new_seed: int, new_type := "") -> void:
	seed_value = new_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = new_seed
	type = new_type if new_type != "" else TYPES[rng.randi() % TYPES.size()]
	var n := SIZE * SIZE
	heights.resize(n); colors.resize(n); levels.resize(n); temp.resize(n); moist.resize(n)
	var r := SIZE * 0.36
	var height_noise := _noise(1, 1.0 / (r * 0.55) * 0.9, 5)
	var warp_x := _noise(2, 1.0 / (r * 0.9), 2)
	var warp_y := _noise(3, 1.0 / (r * 0.9), 2)
	var moist_noise := _noise(4, 1.0 / (r * 0.9), 3)
	var temp_noise := _noise(5, 1.0 / r, 2)
	var ramp_noise := _noise(6, 1.0 / 28.0, 2)
	var dry_dir := Vector2.from_angle(rng.randf() * TAU)
	var warm_dir := Vector2.from_angle(rng.randf() * TAU)
	var amplitude := 0.55 if type == "volcanic" else 0.45
	var falloff := 1.0
	var bump := 0.9 if type == "volcanic" else 0.35
	var tb: float = TEMP_BIAS.get(type, 0.0)
	var mb: float = MOIST_BIAS.get(type, 0.0)
	var c := Vector2(SIZE, SIZE) * 0.5
	for j in SIZE:
		for i in SIZE:
			var x := float(i) - c.x
			var y := float(j) - c.y
			var wx := x + warp_x.get_noise_2d(x, y) * r * 0.30
			var wy := y + warp_y.get_noise_2d(x, y) * r * 0.30
			var d := Vector2(wx, wy).length() / r
			var shape := 1.0 - d * d * falloff
			var core := maxf(0.0, 1.0 - Vector2(x, y).length() / (r * 0.45))
			var e := height_noise.get_noise_2d(wx, wy)
			var k := j * SIZE + i
			var h := 0.6 * shape + amplitude * e - 0.15 + bump * core * core
			levels[k] = h * LEVELS
			moist[k] = clampf(0.5 + 0.55 * moist_noise.get_noise_2d(x, y) + 0.22 * (x * dry_dir.x + y * dry_dir.y) / r + mb, 0.0, 1.0)
			temp[k] = clampf(0.5 + 0.45 * temp_noise.get_noise_2d(x, y) + 0.15 * (x * warm_dir.x + y * warm_dir.y) / r + tb, 0.0, 1.0)
	_terrace(ramp_noise)
	_paint()
	_fine(ramp_noise)
	_pick_spawn()

## Flat terraces with steep faces of about CLIFF_W metres wherever the level
## changes; where the ramp noise is high the ground slopes instead, so
## each terrace has walkable ways up. Contours follow the smooth noise, so
## no grid stair-steps.
func _terrace(ramp_noise: FastNoiseLite) -> void:
	grads.resize(SIZE * SIZE)
	for j in SIZE:
		for i in SIZE:
			var k := j * SIZE + i
			var gx := levels[k + 1] - levels[k - 1] if i > 0 and i < SIZE - 1 else 0.0
			var gy := levels[k + SIZE] - levels[k - SIZE] if j > 0 and j < SIZE - 1 else 0.0
			grads[k] = maxf(0.002, Vector2(gx, gy).length() * 0.5)
	for j in SIZE:
		for i in SIZE:
			var k := j * SIZE + i
			heights[k] = _shape(levels[k], grads[k], ramp_noise.get_noise_2d(i, j))

func _shape(h: float, grad: float, ramp_n: float) -> float:
	if h <= 0.0:
		return h * 1.5
	var w := clampf(grad * CLIFF_W, 0.01, 1.0)
	w = lerpf(w, 1.0, smoothstep(0.48, 0.62, ramp_n))
	var f := floorf(h)
	var t := f + smoothstep(1.0 - w, 1.0, h - f)
	return SHORE_Y * smoothstep(0.0, 0.25, h) + t * LEVEL_H

## Render grid, FINE samples per metre: levels, gradient and colour are
## interpolated, the terrace shape is applied again at this detail, so cliff
## faces are half a metre wide instead of a whole metre.
func _fine(ramp_noise: FastNoiseLite) -> void:
	fine_heights.resize(FS * FS)
	fine_colors.resize(FS * FS)
	var inv := 1.0 / FINE
	for fj in FS:
		var y := fj * inv
		var j0 := mini(int(y), SIZE - 2)
		var ty := y - j0
		for fi in FS:
			var x := fi * inv
			var i0 := mini(int(x), SIZE - 2)
			var tx := x - i0
			var k := j0 * SIZE + i0
			var a := (1.0 - tx) * (1.0 - ty)
			var b := tx * (1.0 - ty)
			var c := (1.0 - tx) * ty
			var d := tx * ty
			var h := levels[k] * a + levels[k + 1] * b + levels[k + SIZE] * c + levels[k + SIZE + 1] * d
			var g := grads[k] * a + grads[k + 1] * b + grads[k + SIZE] * c + grads[k + SIZE + 1] * d
			var fk := fj * FS + fi
			fine_heights[fk] = _shape(h, g, ramp_noise.get_noise_2d(x, y))
			fine_colors[fk] = colors[k] * a + colors[k + 1] * b + colors[k + SIZE] * c + colors[k + SIZE + 1] * d

const SAND := Color(0.93, 0.85, 0.62)
const GRASS := Color(0.45, 0.72, 0.33)
const FOREST := Color(0.27, 0.52, 0.27)
const JUNGLE := Color(0.20, 0.47, 0.24)
const DESERT := Color(0.89, 0.74, 0.47)
const SNOW := Color(0.93, 0.95, 0.98)
const TUNDRA := Color(0.62, 0.70, 0.58)
const ASH := Color(0.36, 0.33, 0.33)
const SEABED := Color(0.35, 0.70, 0.78)
const DEEP := Color(0.12, 0.33, 0.55)

func _paint() -> void:
	for k in SIZE * SIZE:
		var h := levels[k]
		var y := heights[k]
		if h <= 0.0:
			colors[k] = SAND.lerp(SEABED, clampf(-h * 3.0, 0.0, 1.0)).lerp(DEEP, clampf(-h * 0.8 - 0.3, 0.0, 1.0))
			continue
		var t := temp[k] - y * 0.010
		var m := moist[k]
		var col := GRASS
		col = col.lerp(FOREST, smoothstep(0.55, 0.70, m))
		col = col.lerp(JUNGLE, smoothstep(0.62, 0.75, t) * smoothstep(0.6, 0.75, m))
		col = col.lerp(DESERT, smoothstep(0.58, 0.70, t) * (1.0 - smoothstep(0.30, 0.40, m)))
		col = col.lerp(TUNDRA, 1.0 - smoothstep(0.22, 0.32, t))
		col = col.lerp(SNOW, 1.0 - smoothstep(0.10, 0.18, t))
		if type == "volcanic":
			col = col.lerp(ASH, smoothstep(4.0, 6.0, h))
		col = col.lerp(SAND, 1.0 - smoothstep(0.15, 0.30, h))
		colors[k] = col

func _pick_spawn() -> void:
	var best := INF
	for k in SIZE * SIZE:
		var h := levels[k]
		if h < 0.4 or h > 0.9:
			continue
		var p := Vector2(k % SIZE, k / SIZE)
		var d := p.distance_to(Vector2(SIZE, SIZE) * 0.5)
		if d < best:
			best = d
			spawn = p

func height_at(x: float, z: float) -> float:
	var i := clampi(int(round(x)), 0, SIZE - 1)
	var j := clampi(int(round(z)), 0, SIZE - 1)
	return heights[j * SIZE + i]

## Ground kind for props: "" none.
func ground_at(k: int) -> String:
	var h := levels[k]
	if h < 0.0: return ""
	if h < 0.3: return "beach" if temp[k] > 0.5 else ""
	var t := temp[k] - heights[k] * 0.010
	var m := moist[k]
	if t < 0.25: return "cold"
	if m > 0.58: return "forest"
	if t > 0.6 and m < 0.38: return "desert"
	return "grass"
