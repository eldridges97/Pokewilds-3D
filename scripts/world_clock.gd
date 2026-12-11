class_name WorldClock
extends Node
## Day and night, seasons and weather. A day lasts 8 minutes, a season 3
## days. Weather turns over every few minutes by the island's climate:
## rain, snow when cold or in winter, fog, or clear.

const DAY_LEN := 480.0
const SEASON_DAYS := 3
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]

var env: Environment
var sun: DirectionalLight3D
var lamp: OmniLight3D
var time := 0.3          # days since start; .25 sunrise, .75 sunset
var weather := "clear"
var weather_left := 150.0
var wet := 0.0
var cold := 0.5          # island's mean temperature, 0..1
var arid := 0.5
var in_cave := false
var flash := 0.0         # Flash: a bigger, brighter light
var rain: CPUParticles3D
var snow: CPUParticles3D
var rng := RandomNumberGenerator.new()

func setup(e: Environment, s: DirectionalLight3D, player: Node3D) -> void:
	env = e
	sun = s
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.85, 0.6)
	lamp.omni_range = 7.0
	lamp.position = Vector3(0, 1.4, 0)
	player.add_child(lamp)
	rain = _particles(Color(0.75, 0.85, 1.0, 0.8), Vector2(0.03, 0.5), 700, -38.0, 0.9)
	snow = _particles(Color(1, 1, 1), Vector2(0.09, 0.09), 600, -2.5, 6.0)
	player.add_child(rain)
	player.add_child(snow)
	rng.randomize()
	for v in [["PW3D_TIME", "time"], ["PW3D_WEATHER", "weather"]]:
		if OS.get_environment(v[0]) != "":
			set(v[1], float(OS.get_environment(v[0])) if v[1] == "time" else OS.get_environment(v[0]))
			if v[1] == "weather": weather_left = 9999.0

func island(gen: IslandGen) -> void:
	var t := 0.0
	var m := 0.0
	var n := 0
	for k in range(0, gen.temp.size(), 37):
		if gen.water_kind[k] == 0:
			t += gen.temp[k]; m += gen.moist[k]; n += 1
	cold = 1.0 - t / maxf(n, 1)
	arid = 1.0 - m / maxf(n, 1)

func _particles(c: Color, size: Vector2, amount: int, gravity: float, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	p.mesh = q
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(16, 0.5, 16)
	p.position = Vector3(0, 14, -4)
	p.direction = Vector3(0.15, -1, 0)
	p.spread = 4.0
	p.initial_velocity_min = absf(gravity) * 0.3
	p.initial_velocity_max = absf(gravity) * 0.4
	p.gravity = Vector3(0, gravity, 0)
	p.local_coords = false
	p.emitting = false
	return p

func is_night() -> bool:
	var f := fmod(time, 1.0)
	return f < 0.22 or f > 0.78

func season() -> int:
	if OS.get_environment("PW3D_SEASON") != "": return int(OS.get_environment("PW3D_SEASON"))
	return int(floor(time / SEASON_DAYS)) % 4

func label() -> String:
	var hour := int(fmod(time, 1.0) * 24.0)
	return "%s day %d  %02d:00  %s" % [SEASONS[season()], int(time) + 1, hour, weather]

func _process(delta: float) -> void:
	if env == null: return
	time += delta / DAY_LEN
	weather_left -= delta
	if weather_left <= 0.0: _roll()
	var s := season()
	RenderingServer.global_shader_parameter_set("season", float(s))
	# Sun: up from .25 to .75, highest at noon.
	var f := fmod(time, 1.0)
	var elev := sin((f - 0.25) * TAU)
	var day := clampf(elev * 3.0 + 0.35, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(elev) * 4.0, 0.0, 1.0)
	var cloud := 0.0 if weather == "clear" else (0.45 if weather in ["rain", "snow"] else 0.25)
	wet = move_toward(wet, 1.0 if weather == "rain" else 0.0, delta * 0.05)
	RenderingServer.global_shader_parameter_set("wetness", wet)
	if in_cave:
		sun.light_energy = 0.0
		env.ambient_light_color = Color(0.35, 0.3, 0.4)
		env.ambient_light_energy = 0.25
		env.background_color = Color(0.02, 0.02, 0.03)
		env.fog_enabled = false
		lamp.light_energy = 1.6 + flash
		lamp.omni_range = 9.0 + flash * 8.0
		RenderingServer.global_shader_parameter_set("daylight", 0.4)
		rain.emitting = false
		snow.emitting = false
		return
	sun.rotation_degrees = Vector3(-15.0 - 50.0 * maxf(elev, 0.0), -30.0 + (f - 0.5) * 120.0, 0)
	sun.light_energy = 0.9 * day * (1.0 - cloud)
	sun.light_color = Color(1, 1, 1).lerp(Color(1.0, 0.62, 0.38), dusk)
	var night_amb := Color(0.25, 0.32, 0.6)
	env.ambient_light_color = night_amb.lerp(Color(0.75, 0.80, 0.90), day).lerp(Color(1.0, 0.7, 0.55), dusk * 0.4)
	env.ambient_light_energy = lerpf(0.3, 0.55, day) * (1.0 + cloud * 0.4)
	var sky := Color(0.04, 0.06, 0.16).lerp(Color(0.53, 0.78, 0.92), day).lerp(Color(0.95, 0.55, 0.4), dusk * 0.5)
	env.background_color = sky.lerp(Color(0.55, 0.58, 0.62) * day + Color(0.05, 0.05, 0.08), cloud)
	RenderingServer.global_shader_parameter_set("daylight", lerpf(0.35, 1.0, day) * (1.0 - cloud * 0.3))
	lamp.light_energy = (1.0 - day) * (1.4 + flash)
	lamp.omni_range = 7.0 + flash * 6.0
	env.fog_enabled = weather == "fog"
	env.fog_light_color = env.background_color
	env.fog_density = 0.04
	rain.emitting = weather == "rain"
	snow.emitting = weather == "snow"

func _roll() -> void:
	weather_left = rng.randf_range(120.0, 240.0)
	var s := season()
	var r := rng.randf()
	if not Options.get_value("weather_events"):
		weather = "clear"
		return
	var wet_chance := 0.35 * (1.0 - arid * 0.8)
	if r < wet_chance:
		weather = "snow" if cold > 0.6 or (s == 3 and cold > 0.35) else "rain"
	elif r < wet_chance + 0.1 and arid < 0.6:
		weather = "fog"
	else:
		weather = "clear"
