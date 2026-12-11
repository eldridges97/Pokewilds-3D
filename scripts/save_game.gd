class_name SaveGame
extends Node
## One save file: the world seed and which island you're on, where you
## stand, team, boxes, eggs, bag, Pokédex, time and weather, plus a log per
## island of what changed there (gathered, built, planted) that is replayed
## when the island is built again. Saves every 30 s, on island change and
## when the app goes to the background.

const PATH := "user://save3d.dat"
const VERSION := 1

var main: Node
var islands := {}        # "x,y" -> Array of events
var timer := 0.0
var loading := false     # replaying: don't log again

static func exists() -> bool:
	return FileAccess.file_exists(PATH)

static func wipe() -> void:
	if exists(): DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))

func key() -> String:
	return "%d,%d" % [main.world_x, main.world_y]

func log_event(e: Array) -> void:
	if loading or main.cave != null: return
	if not islands.has(key()): islands[key()] = []
	islands[key()].append(e)

func save() -> void:
	if main.gen == null or main.party.team.is_empty() or OS.get_environment("PW3D_SHOT") != "": return
	var p: Vector3 = main.player.global_position if main.cave == null else main.cave_door
	var d := {"v": VERSION, "world_seed": main.world_seed, "home_type": main.home_type, "wx": main.world_x, "wy": main.world_y,
		"pos": p, "team": main.party.team, "boxed": main.party.boxed, "eggs": main.party.eggs,
		"bag": main.survival.bag, "seen": main.menu.seen, "caught": main.menu.caught,
		"time": main.clock.time, "weather": main.clock.weather, "weather_left": main.clock.weather_left,
		"islands": islands, "waypoints": main.waypoints, "can_surf": main.player.can_surf,
		"bosses": main.landmarks.beaten}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null: return
	f.store_var(d)

func load_data() -> Dictionary:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: return {}
	var d = f.get_var()
	return d if d is Dictionary and int(d.get("v", 0)) == VERSION else {}

## Puts a loaded save back (before the island is built).
func restore(d: Dictionary) -> void:
	main.world_seed = int(d.world_seed)
	main.home_type = String(d.get("home_type", ""))
	main.world_x = int(d.wx)
	main.world_y = int(d.wy)
	main.party.team = d.team
	main.party.boxed = d.boxed
	main.party.eggs = d.eggs
	main.survival.bag = d.bag
	main.menu.seen = d.seen
	main.menu.caught = d.caught
	main.clock.time = float(d.time)
	main.clock.weather = String(d.weather)
	main.clock.weather_left = float(d.weather_left)
	main.waypoints = d.get("waypoints", [])
	main.keep_waypoints = true
	main.landmarks.beaten = d.get("bosses", {})
	islands = d.islands
	main.survival._show()

## Replays this island's changes once it is built.
func replay() -> void:
	loading = true
	for e in islands.get(key(), []):
		match String(e[0]):
			"take": Flora.take(e[1], 0.05)
			"place": main.survival.place_named(e[1], e[2])
			"house": main.survival.houses.place(e[1], e[2])
			"plant": main.features.sapling(e[1], float(e[2]))
	loading = false

func _process(delta: float) -> void:
	timer += delta
	if timer > 30.0 and not main.battle.active:
		timer = 0.0
		save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if main != null and main.gen != null: save()
