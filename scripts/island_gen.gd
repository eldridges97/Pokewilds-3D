class_name IslandGen
extends RefCounted
## Island as data: a height map in metres, water, and a ground colour per
## sample. No tiles. Island types, shapes and climate follow the old 2D
## generator (island_noise_generator.gd); terraces, lakes and rivers are new.

const SIZE := 1024         # samples per side, 1 m apart
const W := SIZE / 512.0    # island size against the first 512 m islands
const FEAT := 3.0          # lakes and rivers against the first islands
const LEVEL_H := 2.0       # metres per terrace level
const CLIFF_W := 0.5       # horizontal width of a cliff face, metres
const LEVELS := 20.0
const LV := LEVELS / 5.0     # level thresholds below were tuned at 5 levels
const LAPSE := 0.010 / LV    # colder per metre up (tuned when peaks were ~10 m)       # raw height 1.0 = this many levels
const SHORE_Y := 0.35      # flat lowland height above the sea
const FINE := 2            # render samples per metre
const FS := (SIZE - 1) * FINE + 1
const NO_WATER := -1000.0

const TYPES := ["classic", "volcanic", "frozen", "desert", "jungle", "lakeland",
	"archipelago", "isles", "twin", "hotspot", "arc", "atoll", "caldera",
	"fjordland", "karst", "barrier"]
const TEMP_BIAS := {"frozen": -0.35, "desert": 0.20, "jungle": 0.15, "volcanic": 0.10,
	"hotspot": 0.12, "arc": -0.22, "atoll": 0.20, "fjordland": -0.30, "karst": 0.15}
const MOIST_BIAS := {"desert": -0.15, "jungle": 0.20, "lakeland": 0.15, "volcanic": -0.05,
	"hotspot": 0.10, "atoll": 0.10, "fjordland": 0.30, "karst": 0.25, "barrier": 0.15}
const LAKES := {"lakeland": 7, "classic": 2, "jungle": 2, "frozen": 2, "volcanic": 1,
	"isles": 2, "twin": 2, "fjordland": 2, "karst": 1, "barrier": 2, "hotspot": 1}
const RIVERS := {"classic": 3, "lakeland": 4, "jungle": 5, "frozen": 2, "volcanic": 2,
	"desert": 1, "isles": 3, "twin": 3, "hotspot": 3, "fjordland": 3, "karst": 3,
	"barrier": 3, "caldera": 2, "archipelago": 3}

var seed_value := 0
var roll := PackedFloat32Array()        # gentle rise and fall of the flats, metres
var _edge_t: FastNoiseLite                # fine jitter on climate so biome edges interfinger
var _edge_m: FastNoiseLite
var steps := PackedByteArray()          # levels per cliff, per cell (see _terrace)
var progress := 0.0                   # 0..0.85 while generating (read by the loading screen)
var type := "classic"
var rng := RandomNumberGenerator.new()
# Coarse grid (collision, climate, water), SIZE * SIZE.
var levels := PackedFloat32Array()    # raw height in levels
var grads := PackedFloat32Array()
var heights := PackedFloat32Array()   # ground y in metres after carving
var carve := PackedFloat32Array()     # metres removed by lakes and rivers
var water := PackedFloat32Array()     # water surface y, or NO_WATER
var water_kind := PackedByteArray()   # 0 none, 1 sea, 2 lake, 3 river, 4 lava
var tide := 0.0                       # sea level now (main moves it)
var colors := PackedColorArray()
var ground_id := PackedByteArray()    # painted ground art layer (assets/ground)
var strip_id := PackedByteArray()     # cliff strip row (assets/cliff_strips.png)
var temp := PackedFloat32Array()
var moist := PackedFloat32Array()
# Render grid, FINE samples per metre.
var fine_heights := PackedFloat32Array()
var fine_colors := PackedColorArray()
var fine_water := PackedFloat32Array()  # inland water surface or NO_WATER
var fine_lava := PackedByteArray()      # 1 where that surface is lava
var spawn := Vector2.ZERO
var caves: Array[Vector2i] = []
var sites := {}                   # landmark name -> centre cell   # cave mouths: open cell at the foot of a cliff
var lake_count := 0
var river_count := 0
# Landmass plan (relative to the grid centre, metres).
var centers: Array[Vector2] = []
var radii: Array[float] = []
var bumps: Array[float] = []
var climate_axis := Vector2.ZERO

func _noise(offset: int, frequency: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value + offset * 7919
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n

func generate(new_seed: int, new_type := "") -> void:
	progress = 0.0
	seed_value = new_seed
	rng.seed = new_seed
	type = new_type if new_type != "" else TYPES[rng.randi() % TYPES.size()]
	var n := SIZE * SIZE
	levels.resize(n); grads.resize(n); heights.resize(n); carve.resize(n)
	water.resize(n); temp.resize(n); moist.resize(n); colors.resize(n)
	carve.fill(0.0)
	water.fill(NO_WATER)
	water_kind.resize(n); water_kind.fill(0)
	_plan()
	progress = 0.02
	_fields()
	progress = 0.25
	match type:
		"fjordland": _fjords()
		"karst": _karst_towers()
		"barrier": _barrier_islands()
	_mesas()
	_valleys()
	_terrace()
	progress = 0.35
	_lakes()
	progress = 0.38
	_lava()
	progress = 0.39
	_rivers()
	progress = 0.42
	for k in n:
		# Lake or river water can't stand above the sea where the ground is
		# at sea level (it hovered there as a sheet with falls round it).
		if (water_kind[k] == 2 or water_kind[k] == 3) and heights[k] < 0.05 and water[k] < 0.5:
			water_kind[k] = 0
			water[k] = NO_WATER
		if water_kind[k] == 0 and heights[k] < 0.0:
			water[k] = 0.0
			water_kind[k] = 1
	_edge_t = _noise(21, 1.0 / 11.0, 3)
	_edge_m = _noise(22, 1.0 / 13.0, 3)
	_paint()
	progress = 0.52
	_ground()
	progress = 0.60
	_fine()
	progress = 0.80
	_pick_spawn()
	progress = 0.83
	_caves()
	_sites()
	progress = 0.85

# --- Landmass plans -------------------------------------------------------

func _plan() -> void:
	var s := float(SIZE)
	centers.clear(); radii.clear(); bumps.clear()
	var bump := 0.9 if type in ["volcanic", "hotspot", "arc"] else 0.35
	match type:
		"archipelago":
			_scatter(rng.randi_range(6, 9), s * 0.06, s * 0.12, s * 0.36)
		"isles":
			_scatter(rng.randi_range(3, 4), s * 0.10, s * 0.14, s * 0.42)
		"twin":
			var axis := Vector2.from_angle(rng.randf() * TAU)
			_add(axis * s * 0.2, s * 0.19, 0.35)
			_add(-axis * s * 0.2, s * 0.18, 0.35)
			climate_axis = axis
		"hotspot":
			# Youngest island first: biggest, with a tall volcano; older ones
			# worn down behind it along the chain.
			var dir := Vector2.from_angle(rng.randf() * TAU)
			var r := s * 0.16
			var p := -dir * s * 0.28
			for i in 5:
				_add(p, r, 1.0 - i * 0.22)
				p += dir * (r + r * 0.72 + 10.0)
				r *= 0.72
		"arc":
			var start := rng.randf() * TAU
			var count := rng.randi_range(6, 8)
			for i in count:
				var a := start + (float(i) / (count - 1) - 0.5) * 2.2
				_add(Vector2.from_angle(a) * s * 0.30 - Vector2.from_angle(start) * s * 0.12, s * rng.randf_range(0.05, 0.085), 0.9)
		"atoll", "caldera":
			_add(Vector2.ZERO, s * 0.34, 0.0)
		"barrier":
			_add(Vector2.ZERO, s * 0.28, bump)
		_:
			_add(Vector2.ZERO, s * 0.36, bump)

func _add(c: Vector2, r: float, b: float) -> void:
	centers.append(c); radii.append(r); bumps.append(b)

func _scatter(count: int, rmin: float, rmax: float, spread: float) -> void:
	var tries := 0
	while centers.size() < count and tries < 400:
		tries += 1
		var r := rng.randf_range(rmin, rmax)
		var c := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (spread - r)
		var ok := true
		for i in centers.size():
			if c.distance_to(centers[i]) < r + radii[i] + 12.0:
				ok = false
				break
		if ok:
			_add(c, r, 0.35 if r > rmin * 1.4 else 0.15)

# --- Height and climate ---------------------------------------------------

func _fields() -> void:
	var r_mean := 0.0
	for r in radii: r_mean += r
	r_mean /= radii.size()
	var r_all := float(SIZE) * 0.36
	var height_noise := _noise(1, 1.0 / (r_all * 0.5), 5)
	var warp_x := _noise(2, 1.0 / (r_mean * 0.9), 2)
	var warp_y := _noise(3, 1.0 / (r_mean * 0.9), 2)
	var moist_noise := _noise(4, 1.0 / (r_all * 0.9), 3)
	var temp_noise := _noise(5, 1.0 / r_all, 2)
	var gap_noise := _noise(7, 1.0 / 14.0, 1)
	var dry_dir := Vector2.from_angle(rng.randf() * TAU)
	var warm_dir := Vector2.from_angle(rng.randf() * TAU)
	var pull := 0.15
	if climate_axis != Vector2.ZERO:
		warm_dir = climate_axis
		dry_dir = -climate_axis
		pull = 0.40
	var amplitude := 0.55 if type == "volcanic" else 0.45
	var tb: float = TEMP_BIAS.get(type, 0.0)
	var mb: float = MOIST_BIAS.get(type, 0.0)
	var half := SIZE * 0.5
	var warp := r_mean * (0.30 if centers.size() == 1 else 0.20)
	var breach := rng.randf() * TAU
	for j in SIZE:
		for i in SIZE:
			var x := float(i) - half
			var y := float(j) - half
			var wx := x + warp_x.get_noise_2d(x, y) * warp
			var wy := y + warp_y.get_noise_2d(x, y) * warp
			var e := height_noise.get_noise_2d(wx, wy)
			var k := j * SIZE + i
			var h: float
			if type == "atoll":
				h = _atoll(Vector2(wx, wy), radii[0], e, gap_noise)
			elif type == "caldera":
				h = _caldera(Vector2(wx, wy), radii[0], e, breach)
			else:
				var q := INF
				var nearest := 0
				for c in centers.size():
					var qc := Vector2(wx, wy).distance_to(centers[c]) / radii[c]
					if qc < q:
						q = qc
						nearest = c
				var shape := 1.0 - q * q
				var core := maxf(0.0, 1.0 - Vector2(x, y).distance_to(centers[nearest]) / (radii[nearest] * 0.45))
				# Small islands: less noise and a lower sea cut, so the sea does
				# not swallow them.
				var small := clampf(1.0 - radii[nearest] / (SIZE * 0.3), 0.0, 1.0)
				h = 0.6 * shape + amplitude * (1.0 - 0.4 * small) * e - 0.15 + 0.12 * small + bumps[nearest] * core * core
			levels[k] = h * LEVELS
			moist[k] = clampf(0.5 + 0.55 * moist_noise.get_noise_2d(x, y) + 0.22 * (x * dry_dir.x + y * dry_dir.y) / r_all + mb, 0.0, 1.0)
			temp[k] = clampf(0.5 + 0.45 * temp_noise.get_noise_2d(x, y) + pull * (x * warm_dir.x + y * warm_dir.y) / r_all + tb, 0.0, 1.0)

## An atoll: a low ring of sandy islets round a shallow lagoon, broken by
## passes.
func _atoll(p: Vector2, r: float, e: float, gap_noise: FastNoiseLite) -> float:
	var d := p.length()
	var ring := r * 0.8
	var width := 5.0 + 3.0 * e
	var across := (d - ring) / width
	var land := 0.16 - across * across * 0.16
	if gap_noise.get_noise_2d(p.x, p.y) > 0.35:
		land -= 0.2
	var lagoon := -0.05 if d < ring else -0.05 - (d - ring) / r * 0.6
	return maxf(land, lagoon)

## A caldera: a ring of high, steep crater walls round a flooded crater,
## broken on one side where the sea came in.
func _caldera(p: Vector2, r: float, e: float, breach: float) -> float:
	var d := p.length() / r
	var wall := 1.0 - absf(d - 0.62) / 0.30
	var h := -0.35 + maxf(0.0, wall) * (0.85 + 0.25 * e)
	if d > 0.62:
		h = maxf(h, 0.45 * (1.0 - (d - 0.6) / 0.45) + 0.2 * e)
		h = minf(h, 0.3 - (d - 0.95) * 2.5)
	# The breach: a channel of wavering width (metres), not a straight wedge.
	var gap := absf(angle_difference(p.angle(), breach))
	if gap < 1.2 and d < 1.15:
		var side := p.length() * sin(gap)
		var width := r * (0.06 + 0.05 * e) * (1.0 + 0.5 * sin(d * 9.0 + e * 3.0))
		var cut := smoothstep(width + 10.0, width, side)
		h = lerpf(h, minf(h, -0.2), cut)
	return h

## Fjords: long, narrow sea inlets winding in from the coast, walled by
## the terraces on both sides.
func _fjords() -> void:
	var count := rng.randi_range(6, 9)
	for f in count:
		var a := rng.randf() * TAU
		var p := Vector2(SIZE, SIZE) * 0.5 + Vector2.from_angle(a) * float(SIZE) * 0.45
		var heading := a + PI
		var length := int(rng.randi_range(70, 120) * W)
		var width := rng.randf_range(3.0, 5.0) * W
		for step in length:
			heading += rng.randf_range(-0.12, 0.12)
			p += Vector2.from_angle(heading)
			var w := width * (1.0 - float(step) / length * 0.6)
			_stamp_min(p, w + 2.0, func(d: float) -> float: return -2.0 + 2.2 * smoothstep(w * 0.6, w + 2.0, d))

## Karst: steep limestone towers, many standing in the sea.
func _karst_towers() -> void:
	var count := int(rng.randi_range(30, 45) * W * W)
	var rough := _noise(15, 1.0 / 9.0, 3)
	for t in count:
		var p := Vector2(SIZE, SIZE) * 0.5 + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(SIZE) * 0.44
		var r := rng.randf_range(3.0, 7.0) * W
		var top := rng.randf_range(2.6, 5.5) * LV
		# A few overlapping lobes with ragged, uneven sides, not one cylinder.
		for lobe in rng.randi_range(1, 3):
			var c := p + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.0, 0.7)
			_plateau(c, r * rng.randf_range(0.6, 1.0), top - rng.randf_range(0.0, 1.5) * LV, 2.0, rough, rng.randf_range(1.0, 1.6), rng.randf() * TAU, 0.45)

## Mesas and buttes: flat-topped rock with sheer, ragged sides on dry, warm
## ground (many on desert islands, a few anywhere it is dry).
func _mesas() -> void:
	var want := int(round((6.0 if type == "desert" else 1.5) * W * W))
	var rough := _noise(16, 1.0 / 22.0, 3)
	var placed := 0
	for n in 600:
		if placed >= want: break
		var c := Vector2(rng.randi_range(40, SIZE - 41), rng.randi_range(40, SIZE - 41))
		var k := int(c.y) * SIZE + int(c.x)
		if levels[k] < 0.8 or levels[k] > LEVELS * 0.55 or temp[k] < 0.55 or moist[k] > 0.42: continue
		var r := rng.randf_range(6.0, 26.0) * W * (0.5 if rng.randf() < 0.4 else 1.0)
		_plateau(c, r, levels[k] + rng.randf_range(1.5, 4.0) * LV, 2.5, rough, rng.randf_range(1.0, 2.2), rng.randf() * TAU, 0.35)
		placed += 1

## Raises ground to a flat top inside a ragged outline: radius r (stretched
## along `ang`), sides falling over `edge` metres.
func _plateau(c: Vector2, r: float, top: float, edge: float, n: FastNoiseLite, stretch: float, ang: float, ragged: float) -> void:
	var reach := r * stretch * (1.0 + ragged) + edge + 1.0
	for j in range(maxi(0, int(c.y - reach)), mini(SIZE, int(c.y + reach) + 2)):
		for i in range(maxi(0, int(c.x - reach)), mini(SIZE, int(c.x + reach) + 2)):
			var d := (Vector2(i, j) - c).rotated(-ang)
			d.x /= stretch
			var q := d.length() - r * (1.0 + ragged * n.get_noise_2d(i, j))
			if q > edge: continue
			var k := j * SIZE + i
			var v := top if q <= 0.0 else lerpf(top, levels[k], smoothstep(0.0, edge, q))
			levels[k] = maxf(levels[k], v)

## Barrier islands: long low sandy strips offshore, parallel to the coast.
func _barrier_islands() -> void:
	var count := rng.randi_range(3, 5)
	var ring := radii[0] + 22.0 * W
	for b in count:
		var a0 := rng.randf() * TAU
		var arc := rng.randf_range(0.35, 0.6)
		var steps := int(80 * W)
		for step in steps:
			var a := a0 + arc * step / float(steps - 1)
			var p := Vector2(SIZE, SIZE) * 0.5 + Vector2.from_angle(a) * (ring + sin(step * 0.15 / W) * 3.0 * W)
			var w := 3.5 * W * sin(PI * step / float(steps - 1)) + 0.5
			_stamp_max(p, w + 2.0, func(d: float) -> float: return 0.9 * (1.0 - d / (w + 2.0)) - 0.3)

func _stamp_min(p: Vector2, reach: float, f: Callable) -> void:
	for j in range(maxi(0, int(p.y - reach)), mini(SIZE, int(p.y + reach) + 2)):
		for i in range(maxi(0, int(p.x - reach)), mini(SIZE, int(p.x + reach) + 2)):
			var d := Vector2(i, j).distance_to(p)
			if d <= reach:
				var k := j * SIZE + i
				levels[k] = minf(levels[k], f.call(d))

func _stamp_max(p: Vector2, reach: float, f: Callable) -> void:
	for j in range(maxi(0, int(p.y - reach)), mini(SIZE, int(p.y + reach) + 2)):
		for i in range(maxi(0, int(p.x - reach)), mini(SIZE, int(p.x + reach) + 2)):
			var d := Vector2(i, j).distance_to(p)
			if d <= reach:
				var k := j * SIZE + i
				levels[k] = maxf(levels[k], f.call(d))

## Erosion: winding valleys cut into the high ground, deeper the higher it
## is (never down to the shore), so plateaus break into spurs, mesas and
## buttes instead of rising in even rings.
func _valleys() -> void:
	var vn := _noise(18, 1.0 / (110.0 * W), 3)
	var wx := _noise(19, 1.0 / (200.0 * W), 2)
	var wy := _noise(20, 1.0 / (200.0 * W), 2)
	for j in SIZE:
		for i in SIZE:
			var k := j * SIZE + i
			if levels[k] <= 1.0: continue
			var x := i + wx.get_noise_2d(i, j) * 60.0 * W
			var y := j + wy.get_noise_2d(i, j) * 60.0 * W
			var r := pow(1.0 - absf(vn.get_noise_2d(x, y)), 7.0)
			levels[k] -= r * minf(levels[k] - 1.0, LEVELS * 0.5) * 0.6

# --- Terraces -------------------------------------------------------------

var _ramp_noise: FastNoiseLite

## Flat terraces with steep faces CLIFF_W metres wide wherever the level
## changes; where the ramp noise is high the ground slopes instead, so each
## terrace has walkable ways up. Contours follow the smooth noise, so no
## grid stair-steps.
func _terrace() -> void:
	_ramp_noise = _noise(6, 1.0 / 28.0, 2)
	# How many levels each cliff spans: 1 (the old 2 m steps) in the lowlands,
	# up to 4 (8 m faces with wide flats between) in rugged country, in big
	# patches so whole areas read as stepped hills, tall bluffs or plateaus.
	var step_noise := _noise(14, 1.0 / (220.0 * W), 2)
	steps.resize(SIZE * SIZE)
	for j in SIZE:
		for i in SIZE:
			var k := j * SIZE + i
			var v := step_noise.get_noise_2d(i, j) * 0.9 + clampf(levels[k] / LEVELS, 0.0, 1.0) * 0.9 - 0.15
			steps[k] = 1 if v < 0.1 or levels[k] < 1.5 else (2 if v < 0.35 else (3 if v < 0.6 else 4))
	for j in SIZE:
		for i in SIZE:
			var k := j * SIZE + i
			var gx := levels[k + 1] - levels[k - 1] if i > 0 and i < SIZE - 1 else 0.0
			var gy := levels[k + SIZE] - levels[k - SIZE] if j > 0 and j < SIZE - 1 else 0.0
			grads[k] = maxf(0.002, Vector2(gx, gy).length() * 0.5)
	# Flats are never quite level: a slow rise and fall of up to ~0.6 m.
	var roll_noise := _noise(17, 1.0 / 45.0, 2)
	roll.resize(SIZE * SIZE)
	for j in SIZE:
		for i in SIZE:
			var k := j * SIZE + i
			roll[k] = roll_noise.get_noise_2d(i, j) * 0.9 * smoothstep(0.3, 1.2, levels[k])
			heights[k] = _shape(levels[k], grads[k], _ramp_noise.get_noise_2d(i, j), steps[k]) + roll[k]

func _shape(h: float, grad: float, ramp_n: float, st: int = 1) -> float:
	if h <= 0.0:
		return h * 3.0
	var sf := float(st)
	var hs := h / sf
	var w := clampf(grad / sf * CLIFF_W, 0.01, 1.0)
	w = lerpf(w, 1.0, smoothstep(0.48, 0.62, ramp_n))
	var f := floorf(hs)
	var x := hs - f
	# The lower third of each drop is a scree apron spreading out from the
	# cliff's foot (concave), the rest the sheer face.
	var w2 := minf(1.0, w * 4.0 + 0.08)
	var scree := pow(smoothstep(1.0 - w2, 1.0 - w * 0.6, x), 1.8)
	var t := (f + 0.35 * scree + 0.65 * smoothstep(1.0 - w, 1.0, x)) * sf
	return SHORE_Y * smoothstep(0.0, 0.25, h) + t * LEVEL_H

func _lower(k: int, y: float) -> void:
	if y < heights[k]:
		carve[k] += heights[k] - y
		heights[k] = y

# --- Lakes ----------------------------------------------------------------

## Lakes sit in a terrace: the water is a little below the rim, the bed
## deepens towards the middle.
func _lakes() -> void:
	var want: int = int(round(LAKES.get(type, 0) * W))
	var lake_noise := _noise(8, 1.0 / (9.0 * FEAT), 2)
	var seeds: Array[Vector2i] = []
	var tries := 0
	while seeds.size() < want and tries < 600:
		tries += 1
		var c := Vector2i(rng.randi_range(24, SIZE - 25), rng.randi_range(24, SIZE - 25))
		var k := c.y * SIZE + c.x
		var lv := levels[k]
		if lv < 0.6 or lv > LEVELS * 0.8 or water_kind[k] != 0:
			continue
		var far := true
		for s in seeds:
			if Vector2(s).distance_to(Vector2(c)) < (45.0 + 40.0 * FEAT) * W * 0.5: far = false
		if not far: continue
		# The whole basin must stay on this terrace and away from the sea.
		var r := rng.randf_range(6.0, 12.0) * FEAT * (1.3 if type == "lakeland" else 1.0)
		var f := floorf(lv)
		var ok := true
		for a in 16:
			var p := Vector2(c) + Vector2.from_angle(a * TAU / 16.0) * (r + 3.0)
			var pk := int(p.y) * SIZE + int(p.x)
			if levels[pk] < 0.3 or floorf(levels[pk]) < f:
				ok = false
				break
		if not ok: continue
		seeds.append(c)
		var cells := []
		var rim := INF
		var reach := int(r * 1.5) + 2
		for j in range(c.y - reach, c.y + reach + 1):
			for i in range(c.x - reach, c.x + reach + 1):
				var d := Vector2(i, j).distance_to(Vector2(c))
				var wob := r * (1.0 + 0.4 * lake_noise.get_noise_2d(i, j))
				var m := 1.0 - d / wob
				var ck := j * SIZE + i
				if m > 0.0 and floorf(levels[ck]) >= f:
					cells.append([ck, m])
				elif m > -0.25:
					rim = minf(rim, heights[ck])
		var surface := minf(rim, heights[k]) - 0.3
		for cell in cells:
			var ck: int = cell[0]
			var m: float = cell[1]
			_lower(ck, surface - 0.25 - 2.2 * pow(m, 0.6))
			water[ck] = surface
			water_kind[ck] = 2
	lake_count = seeds.size()

# --- Lava -----------------------------------------------------------------

## Volcanoes hold a pool of lava in the summit, a little below the rim.
func _lava() -> void:
	if not type in ["volcanic", "hotspot", "arc"]: return
	var wob := _noise(13, 1.0 / 6.0, 2)
	var half := SIZE * 0.5
	for c in centers.size():
		if bumps[c] < 0.7: continue
		var centre := centers[c] + Vector2(half, half)
		var peak := Vector2i(centre)
		var reach := int(radii[c] * 0.35)
		for j in range(peak.y - reach, peak.y + reach + 1):
			for i in range(peak.x - reach, peak.x + reach + 1):
				if i < 0 or j < 0 or i >= SIZE or j >= SIZE: continue
				if heights[j * SIZE + i] > heights[peak.y * SIZE + peak.x]: peak = Vector2i(i, j)
		var top := heights[peak.y * SIZE + peak.x]
		if top < LEVEL_H * 2.0: continue
		var r := clampf(radii[c] * 0.12, 4.0 * W, 9.0 * W)
		# The lava sits below the lowest point of the rim round the pool, so
		# it lies in a crater instead of standing above the slope.
		var rim := top
		for a in 48:
			var q := Vector2(peak) + Vector2.from_angle(TAU * a / 48.0) * (r * 1.4 + 1.0)
			rim = minf(rim, heights[clampi(int(q.y), 0, SIZE - 1) * SIZE + clampi(int(q.x), 0, SIZE - 1)])
		var surface := rim - 0.5
		for j in range(peak.y - int(r * 1.5), peak.y + int(r * 1.5) + 1):
			for i in range(peak.x - int(r * 1.5), peak.x + int(r * 1.5) + 1):
				if i < 0 or j < 0 or i >= SIZE or j >= SIZE: continue
				var m := 1.0 - Vector2(i, j).distance_to(Vector2(peak)) / (r * (1.0 + 0.35 * wob.get_noise_2d(i, j)))
				if m <= 0.0: continue
				var k := j * SIZE + i
				# Only on the summit itself: past its rim the slope drops
				# away and the lava hung down the cliffs like a curtain.
				if heights[k] < surface + 0.1: continue
				_lower(k, surface - 0.3 - 0.8 * m)
				water[k] = surface
				water_kind[k] = 4
		# The crater's inner wall: a sloped bowl round the pool, so no rock
		# needles stand between the lava and the rim.
		for j in range(peak.y - int(r * 2.2), peak.y + int(r * 2.2) + 1):
			for i in range(peak.x - int(r * 2.2), peak.x + int(r * 2.2) + 1):
				if i < 0 or j < 0 or i >= SIZE or j >= SIZE: continue
				var k := j * SIZE + i
				if water_kind[k] == 4: continue
				var dd := Vector2(i, j).distance_to(Vector2(peak)) - r * (1.0 + 0.35 * wob.get_noise_2d(i, j))
				if dd > r * 1.1: continue
				_lower(k, surface + 0.4 + maxf(dd, 0.0) * 1.3)

# --- Rivers ---------------------------------------------------------------

## Rivers run downhill from the high ground to a lake or the sea, cutting a
## channel; where they drop off a terrace, the water pours down the face.
func _rivers() -> void:
	var want: int = int(round(RIVERS.get(type, 1) * W))
	var meander := _noise(9, 1.0 / 18.0, 1)
	var sources: Array[Vector2] = []
	var tries := 0
	while river_count < want and tries < 300:
		tries += 1
		var c := Vector2(rng.randi_range(20, SIZE - 21), rng.randi_range(20, SIZE - 21))
		var k := int(c.y) * SIZE + int(c.x)
		if levels[k] < LEVELS * 0.45 or water_kind[k] != 0: continue
		var far := true
		for s in sources:
			if s.distance_to(c) < 50.0 * FEAT: far = false
		if not far: continue
		var path := _trace(c, meander)
		if path.is_empty(): continue
		sources.append(c)
		_cut_river(path)
		river_count += 1

func _sample(arr: PackedFloat32Array, p: Vector2) -> float:
	var i := clampi(int(p.x), 0, SIZE - 2)
	var j := clampi(int(p.y), 0, SIZE - 2)
	var tx := clampf(p.x - i, 0.0, 1.0)
	var ty := clampf(p.y - j, 0.0, 1.0)
	var k := j * SIZE + i
	return lerpf(lerpf(arr[k], arr[k + 1], tx), lerpf(arr[k + SIZE], arr[k + SIZE + 1], tx), ty)

func _trace(start: Vector2, meander: FastNoiseLite) -> PackedVector2Array:
	var path := PackedVector2Array()
	var p := start
	var dir := Vector2.ZERO
	for step in int(600 * W):
		path.append(p)
		var k := int(p.y) * SIZE + int(p.x)
		if levels[k] < 0.0 or water_kind[k] == 2:
			return path if path.size() >= 30 else PackedVector2Array()
		var gx := _sample(levels, p + Vector2(1.5, 0)) - _sample(levels, p - Vector2(1.5, 0))
		var gy := _sample(levels, p + Vector2(0, 1.5)) - _sample(levels, p - Vector2(0, 1.5))
		var down := -Vector2(gx, gy)
		if down.length() > 0.01:
			down = down.normalized()
		else:
			down = dir
		if dir == Vector2.ZERO: dir = down
		if dir == Vector2.ZERO: return PackedVector2Array()
		dir = (dir * 0.6 + down * 0.4 + dir.orthogonal() * meander.get_noise_2d(p.x, p.y) * 0.5).normalized()
		p += dir
		if p.x < 2 or p.y < 2 or p.x > SIZE - 3 or p.y > SIZE - 3:
			return PackedVector2Array()
	return PackedVector2Array()

func _cut_river(path: PackedVector2Array) -> void:
	var surface := INF
	var best := {}
	for n in path.size():
		var p := path[n]
		# The water never runs uphill: where the ground rises the channel cuts
		# deeper instead.
		surface = minf(surface, _sample(heights, p) - 0.15)
		var w := minf(1.6 + n * 0.02, 3.5 * FEAT)
		for j in range(int(p.y - w) - 1, int(p.y + w) + 2):
			for i in range(int(p.x - w) - 1, int(p.x + w) + 2):
				var d := Vector2(i, j).distance_to(p)
				if d > w: continue
				var k := j * SIZE + i
				if water_kind[k] == 2: continue
				if not best.has(k) or d < best[k][0]:
					best[k] = [d, surface, w]
	for k in best:
		var d: float = best[k][0]
		var s: float = best[k][1]
		var w: float = best[k][2]
		_lower(k, s - 0.15 - 0.45 * (1.0 - (d / w) * (d / w)))
		water[k] = s if water_kind[k] != 3 else maxf(water[k], s)
		water_kind[k] = 3

# --- Colour ---------------------------------------------------------------

const SAND := Color(0.93, 0.85, 0.62)
const GRASS := Color(0.45, 0.72, 0.33)
const FOREST := Color(0.27, 0.52, 0.27)
const JUNGLE := Color(0.20, 0.47, 0.24)
const DESERT := Color(0.89, 0.74, 0.47)
const SNOW := Color(0.93, 0.95, 0.98)
const TUNDRA := Color(0.62, 0.70, 0.58)
const ASH := Color(0.36, 0.33, 0.33)
const BED := Color(0.62, 0.58, 0.46)
const SEABED := Color(0.80, 0.78, 0.62)

func _paint() -> void:
	for k in SIZE * SIZE:
		var h := levels[k]
		var y := heights[k]
		if water_kind[k] == 1:
			colors[k] = SEABED.lerp(Color(0.45, 0.55, 0.50), clampf(-y / 6.0, 0.0, 1.0))
			continue
		if water_kind[k] >= 2:
			colors[k] = BED
			continue
		var t := temp[k] - y * LAPSE + 0.05 * _edge_t.get_noise_2d(k % SIZE, k / SIZE)
		var m := moist[k] + 0.07 * _edge_m.get_noise_2d(k % SIZE, k / SIZE)
		var col := GRASS
		col = col.lerp(FOREST, smoothstep(0.55, 0.70, m))
		col = col.lerp(JUNGLE, smoothstep(0.62, 0.75, t) * smoothstep(0.6, 0.75, m))
		col = col.lerp(DESERT, smoothstep(0.58, 0.70, t) * (1.0 - smoothstep(0.30, 0.40, m)))
		col = col.lerp(TUNDRA, 1.0 - smoothstep(0.22, 0.32, t))
		col = col.lerp(SNOW, 1.0 - smoothstep(0.10, 0.18, t))
		if type in ["volcanic", "hotspot", "arc"]:
			col = col.lerp(ASH, smoothstep(4.0 * LV, 6.0 * LV, h))
		if type == "atoll":
			col = col.lerp(SAND, 0.55)
		col = col.lerp(SAND, 1.0 - smoothstep(0.15, 0.30, h))
		if carve[k] > 0.05:
			col = col.lerp(BED, 0.5)
		colors[k] = col

# --- Painted ground art -----------------------------------------------------

## Layers in assets/ground (file number = id).
enum G { MEADOW, SAND, FLOOR, SAVANNA, TALL, DIRT, DESERT, BADLANDS, VOLCANO,
	ASH, SNOW, ICE, SWAMP_MUD, SWAMP_GRASS, ALPINE, TAIGA, HAUNTED, MUDFLAT, PATH, SALT }
## Cliff strip rows: 0 forest, 1 sandstone, 2 swamp, 3 ice, 4 sea cliff,
## 5 badlands, 6 basalt, 7 mountain stone (the painted build's Gemini strips).

## Which painted ground each metre gets, and which rock its cliff faces
## show, from the same climate as the colours (the painter's kinds).
func _ground() -> void:
	ground_id.resize(SIZE * SIZE)
	strip_id.resize(SIZE * SIZE)
	var patch := _noise(11, 1.0 / 9.0, 2)
	var volcanic := type in ["volcanic", "hotspot", "arc"]
	# Haunted woods: a few dark patches inside the forest.
	var haunt := _noise(12, 1.0 / 40.0, 2)
	# Cliff rock is picked by the highest ground nearby (8 m blocks, spread
	# one block), so a whole face, foot to lip, keeps the rock of its top.
	var nb := SIZE / 8
	var bm := PackedFloat32Array()
	bm.resize(nb * nb)
	bm.fill(-100.0)
	for j in SIZE:
		for i in SIZE:
			var b := (j / 8) * nb + i / 8
			bm[b] = maxf(bm[b], levels[j * SIZE + i])
	var bx := PackedFloat32Array()
	bx.resize(nb * nb)
	for bj in nb:
		for bi in nb:
			var v := -100.0
			for dj in range(maxi(bj - 1, 0), mini(bj + 2, nb)):
				for di in range(maxi(bi - 1, 0), mini(bi + 2, nb)):
					v = maxf(v, bm[dj * nb + di])
			bx[bj * nb + bi] = v
	for j in SIZE:
		for i in SIZE:
			var k := j * SIZE + i
			var h := levels[k]
			var t := temp[k] - heights[k] * LAPSE + 0.05 * _edge_t.get_noise_2d(i, j)
			var m := moist[k] + 0.07 * _edge_m.get_noise_2d(i, j)
			var n := patch.get_noise_2d(i, j)
			var g := G.MEADOW
			if water_kind[k] == 1:
				g = G.SAND
			elif water_kind[k] >= 2 or carve[k] > 0.3:
				g = G.MUDFLAT
			elif h < 0.3:
				g = G.SNOW if t < 0.18 else (G.SALT if type == "desert" and n > 0.3 else G.SAND)
			elif volcanic and h > LEVELS * 0.85:
				# Crater rim: warm rock and ash even on a cold island.
				g = G.VOLCANO if n > -0.2 else G.ASH
			elif t < 0.14:
				g = G.ICE if n > 0.55 else G.SNOW
			elif t < 0.27:
				g = G.TAIGA
			elif volcanic and h > LEVELS * 0.75:
				g = G.VOLCANO if n > -0.2 else G.ASH
			elif volcanic and h > LEVELS * 0.6:
				g = G.ASH
			elif t > 0.55 and m < 0.42 and h > LEVELS * 0.45:
				# Dry high ground (mesa and butte tops): red rock and sand.
				g = G.BADLANDS if n > -0.55 else G.DESERT
			elif h > LEVELS * 0.72:
				g = G.FLOOR
			elif h > LEVELS * 0.6:
				g = G.ALPINE
			elif t > 0.6 and m < 0.36:
				g = G.BADLANDS if h > 1.6 * LV and n > 0.1 else G.DESERT
			elif t > 0.58 and m < 0.48:
				g = G.SAVANNA
			elif m > 0.74 and h < 1.6 * LV:
				g = G.SWAMP_MUD if n > 0.25 else G.SWAMP_GRASS
			elif m > 0.58:
				g = G.HAUNTED if haunt.get_noise_2d(i, j) > 0.5 and t < 0.55 else G.TALL
			elif n > 0.62:
				g = G.DIRT
			if type == "karst" and h > 2.0 * LV: g = G.FLOOR
			ground_id[k] = g
			# Cliff rock from the smooth climate only (no patch noise), so one
			# face keeps one rock instead of alternating stripes of two.
			var h_top := bx[(j / 8) * nb + i / 8]
			var t0 := temp[k] - h_top * LEVEL_H * LAPSE
			var m0 := moist[k]
			var s := 0
			h = h_top
			if water_kind[k] != 0: s = 0
			elif volcanic and h > LEVELS * 0.6: s = 6
			elif t0 < 0.16: s = 3
			elif type == "karst" and h > 2.0 * LV: s = 7
			elif t0 > 0.55 and m0 < 0.42 and h > LEVELS * 0.45: s = 5
			elif h > LEVELS * 0.6 or t0 < 0.27: s = 7
			elif t0 > 0.6 and m0 < 0.36: s = 5 if h > 1.6 * LV else 1
			elif t0 > 0.58 and m0 < 0.48: s = 1
			elif m0 > 0.74 and h < 1.6 * LV: s = 2
			if s == 0 and h < 1.6 * LV and _near_sea(i, j): s = 4
			strip_id[k] = s

func _near_sea(i: int, j: int) -> bool:
	for d in [Vector2i(6, 0), Vector2i(-6, 0), Vector2i(0, 6), Vector2i(0, -6)]:
		var q: Vector2i = Vector2i(i, j) + d
		if q.x >= 0 and q.y >= 0 and q.x < SIZE and q.y < SIZE and water_kind[q.y * SIZE + q.x] == 1:
			return true
	return false

# --- Render grid ----------------------------------------------------------

## FINE samples per metre: levels, gradient, carving and colour are
## interpolated and the terrace shape applied again at this detail, so cliff
## faces are half a metre wide.
func _fine() -> void:
	fine_heights.resize(FS * FS)
	fine_colors.resize(FS * FS)
	fine_water.resize(FS * FS)
	fine_lava.resize(FS * FS)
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
			var w0 := (1.0 - tx) * (1.0 - ty)
			var w1 := tx * (1.0 - ty)
			var w2 := (1.0 - tx) * ty
			var w3 := tx * ty
			var k1 := k + 1
			var k2 := k + SIZE
			var k3 := k + SIZE + 1
			var h := levels[k] * w0 + levels[k1] * w1 + levels[k2] * w2 + levels[k3] * w3
			var g := grads[k] * w0 + grads[k1] * w1 + grads[k2] * w2 + grads[k3] * w3
			var cv := carve[k] * w0 + carve[k1] * w1 + carve[k2] * w2 + carve[k3] * w3
			var rl := roll[k] * w0 + roll[k1] * w1 + roll[k2] * w2 + roll[k3] * w3
			var fk := fj * FS + fi
			var near := (j0 + int(ty + 0.5)) * SIZE + i0 + int(tx + 0.5)
			fine_heights[fk] = _shape(h, g, _ramp_noise.get_noise_2d(x, y), steps[near]) + rl - cv
			fine_colors[fk] = colors[k] * w0 + colors[k1] * w1 + colors[k2] * w2 + colors[k3] * w3
			var wy := 0.0
			var ww := 0.0
			if water_kind[k] >= 2: wy += water[k] * w0; ww += w0
			if water_kind[k1] >= 2: wy += water[k1] * w1; ww += w1
			if water_kind[k2] >= 2: wy += water[k2] * w2; ww += w2
			if water_kind[k3] >= 2: wy += water[k3] * w3; ww += w3
			fine_water[fk] = wy / ww if ww > 0.0 else NO_WATER
			# Mostly under a lake or river: keep the bed below the surface so
			# no ground pokes through the shallows.
			if ww > 0.7:
				fine_heights[fk] = minf(fine_heights[fk], fine_water[fk] - 0.12)
			fine_lava[fk] = 1 if water_kind[k] == 4 or water_kind[k1] == 4 or water_kind[k2] == 4 or water_kind[k3] == 4 else 0

## Up to three cave mouths at the foot of tall cliffs (facing the camera),
## on rocky, snowy or volcanic ground, far apart.
func _caves() -> void:
	caves.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 404
	var picks: Array = []
	for j in range(6, SIZE - 6, 2):
		for i in range(6, SIZE - 6, 2):
			var k := j * SIZE + i
			if water_kind[k] != 0 or water_kind[k + SIZE] != 0: continue
			var g := ground_id[k]
			if g in [G.SAND, G.SWAMP_MUD, G.SWAMP_GRASS, G.MUDFLAT, G.SALT]: continue
			var h := heights[k]
			if absf(heights[k + 1] - h) > 0.3 or absf(heights[k - 1] - h) > 0.3 or absf(heights[k + SIZE] - h) > 0.3: continue
			var need := LEVEL_H * 0.9
			if heights[k - 2 * SIZE] - h < need or heights[k - 2 * SIZE + 1] - h < need or heights[k - 2 * SIZE - 1] - h < need or heights[k - 3 * SIZE] - h < need: continue
			picks.append(Vector2i(i, j))
	# Shuffle with this island's own rng (Array.shuffle() used the global one,
	# so caves moved every time the island was built), rocky ground first.
	for n in range(picks.size() - 1, 0, -1):
		var m := rng.randi_range(0, n)
		var t = picks[n]
		picks[n] = picks[m]
		picks[m] = t
	var rocky := [G.FLOOR, G.ALPINE, G.SNOW, G.VOLCANO, G.ASH, G.BADLANDS, G.DIRT, G.TAIGA]
	var first := picks.filter(func(a): return ground_id[a.y * SIZE + a.x] in rocky)
	first.append_array(picks.filter(func(a): return not ground_id[a.y * SIZE + a.x] in rocky))
	picks = first
	for p in picks:
		var ok := true
		for c in caves:
			if c.distance_to(p) < 70: ok = false
		if ok: caves.append(p)
		if caves.size() >= 3: break

func near_cave(i: int, j: int) -> bool:
	for c in caves:
		if absi(c.x - i) <= 2 and absi(c.y - j) <= 2: return true
	for s in sites:
		if absi(sites[s].x - i) <= 7 and absi(sites[s].y - j) <= 6: return true
	return false

## Flat open ground for the landmarks: the haunted mansion (about one island
## in three, never on the first one) and Unown ruins (one in two).
func _sites() -> void:
	var picks := []
	if rng.randf() < 0.4: picks.append(["mansion", 6, 5])
	if rng.randf() < 0.5: picks.append(["ruins", 4, 4])
	for p in picks:
		var found: Array[Vector2i] = []
		for j in range(12, SIZE - 12, 3):
			for i in range(12, SIZE - 12, 3):
				var k := j * SIZE + i
				if levels[k] < 0.35 or water_kind[k] != 0 or Vector2(i, j).distance_to(spawn) < 45.0: continue
				var ok := true
				for dj in range(-p[2] - 1, p[2] + 2):
					for di in range(-p[1] - 1, p[1] + 2):
						var q := k + dj * SIZE + di
						if absf(heights[q] - heights[k]) > 0.25 or water_kind[q] != 0:
							ok = false
							break
					if not ok: break
				if not ok: continue
				for c in caves:
					if Vector2(c).distance_to(Vector2(i, j)) < 14.0: ok = false
				for s in sites:
					if Vector2(sites[s]).distance_to(Vector2(i, j)) < 30.0: ok = false
				if ok: found.append(Vector2i(i, j))
		if not found.is_empty(): sites[p[0]] = found[rng.randi() % found.size()]

func _pick_spawn() -> void:
	var best := INF
	var main := centers[0] + Vector2(SIZE, SIZE) * 0.5
	spawn = main
	for j in range(4, SIZE - 4):
		for i in range(4, SIZE - 4):
			var k := j * SIZE + i
			var h := levels[k]
			if h < 0.4 or h > 0.9 or water_kind[k] != 0:
				continue
			var d := Vector2(i, j).distance_to(main)
			if d >= best: continue
			# Open, flat ground all round (not a pit or a ledge).
			var flat := true
			for dj in range(-4, 5, 2):
				for di in range(-4, 5, 2):
					var kk := k + dj * SIZE + di
					if absf(heights[kk] - heights[k]) > 0.3 or water_kind[kk] != 0:
						flat = false
			if flat:
				best = d
				spawn = Vector2(i, j)

## Lowest of the four ground samples round a point: anything below this is
## under the island.
func height_min(x: float, z: float) -> float:
	if fine_heights.is_empty():
		var i := clampi(int(x), 0, SIZE - 2)
		var j := clampi(int(z), 0, SIZE - 2)
		var k := j * SIZE + i
		return minf(minf(heights[k], heights[k + 1]), minf(heights[k + SIZE], heights[k + SIZE + 1]))
	var fi := clampi(int(x * FINE), 0, FS - 2)
	var fj := clampi(int(z * FINE), 0, FS - 2)
	var f := fj * FS + fi
	return minf(minf(fine_heights[f], fine_heights[f + 1]), minf(fine_heights[f + FS], fine_heights[f + FS + 1]))

## Ground height as drawn: the render mesh's 0.5 m samples (the coarse 1 m
## heights differ from it at cliffs, which let the player sink into them).
func height_at(x: float, z: float) -> float:
	if fine_heights.is_empty():
		return heights[clampi(int(round(z)), 0, SIZE - 1) * SIZE + clampi(int(round(x)), 0, SIZE - 1)]
	var fx := clampf(x * FINE, 0.0, FS - 1.001)
	var fz := clampf(z * FINE, 0.0, FS - 1.001)
	var fi := int(fx)
	var fj := int(fz)
	var tx := fx - fi
	var tz := fz - fj
	var f := fj * FS + fi
	# Same triangle split as TerrainBuilder: along the flatter diagonal.
	var h0 := fine_heights[f]
	var h1 := fine_heights[f + 1]
	var h2 := fine_heights[f + FS]
	var h3 := fine_heights[f + FS + 1]
	if absf(h0 - h3) <= absf(h1 - h2):
		if tx >= tz: return h0 + (h1 - h0) * tx + (h3 - h1) * tz
		return h0 + (h3 - h2) * tx + (h2 - h0) * tz
	if tx + tz <= 1.0: return h0 + (h1 - h0) * tx + (h2 - h0) * tz
	return h3 + (h2 - h3) * (1.0 - tx) + (h1 - h3) * (1.0 - tz)

## Depth of water at a point (0 on dry ground; deep beyond the map).
func water_depth(x: float, z: float) -> float:
	# Past the edge the open sea goes on (to the next island).
	if x < 0 or z < 0 or x > SIZE - 1 or z > SIZE - 1:
		var e := clampi(int(round(z)), 0, SIZE - 1) * SIZE + clampi(int(round(x)), 0, SIZE - 1)
		return maxf(0.0, tide - heights[e]) if water_kind[e] == 1 else 0.0
	var k := clampi(int(round(z)), 0, SIZE - 1) * SIZE + clampi(int(round(x)), 0, SIZE - 1)
	if water_kind[k] == 0: return 0.0
	if water_kind[k] == 4: return 99.0   # lava
	return maxf(0.0, water[k] + (tide if water_kind[k] == 1 else 0.0) - heights[k])

## Ground kind for props: "" none.
func ground_at(k: int) -> String:
	if water_kind[k] != 0 or carve[k] > 0.05: return ""
	var h := levels[k]
	if h < 0.0: return ""
	if h < 0.3: return "beach" if temp[k] > 0.5 else ""
	var t := temp[k] - heights[k] * LAPSE
	var m := moist[k]
	if t < 0.25: return "cold"
	if m > 0.58: return "forest"
	if t > 0.6 and m < 0.38: return "desert"
	return "grass"
