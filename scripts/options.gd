class_name Options
extends RefCounted
## Settings from the 2D build that apply in 3D, kept in user://options3d.cfg
## (settings only, not a save game).

const PATH := "user://options3d.cfg"
const DEFAULTS := {"sound": 100, "music": 100, "cries": 100, "minimap": true, "fps_counter": false, "auto_run": false,
	"map_waypoint": true, "weather_events": true, "shiny_sparkles": true, "game_speed": 1.0, "zoom": 1.0}
const GAME_SPEEDS := [1.0, 1.5, 2.0, 3.0, 4.0]
static var values := {}

static func load_all() -> void:
	values = DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k in DEFAULTS: values[k] = cfg.get_value("options", k, DEFAULTS[k])

static func save_all() -> void:
	var cfg := ConfigFile.new()
	for k in values: cfg.set_value("options", k, values[k])
	cfg.save(PATH)

static func get_value(k: String):
	if values.is_empty(): load_all()
	return values.get(k, DEFAULTS.get(k))

static func set_value(k: String, v) -> void:
	if values.is_empty(): load_all()
	values[k] = v
	save_all()
