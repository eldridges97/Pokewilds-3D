class_name Music
extends Node
## The old build's soundtrack by place: route tracks by biome (from
## SourceRouteData.ROUTE_MUSIC), night, caves, landmarks, battles. Fades
## between tracks; the sound volume option scales it.

var main: Node
var player := AudioStreamPlayer.new()
var current := ""
var override := ""            # a battle track while one is on
var pick := {}                # place -> track chosen for this visit
var check := 0.0
var fade := 1.0

const PLACE := {"FOREST": "forest1", "DEEP_FOREST": "deep_forest", "DESERT": "desert1", "OASIS": "oasis1",
	"VOLCANO": "volcano1", "GRAVEYARD": "graveyard1", "WOODED_LAKE": "wooded_lake1", "SNOW": "snow1",
	"SAVANNA": "savanna1", "MOUNTAIN": "mountain1", "BEACH": "beach1", "RIVER": "meadow1"}

func _ready() -> void:
	add_child(player)
	player.bus = "Master"

func battle(track: String) -> void:
	override = track
	check = 0.0

func _want() -> String:
	if override != "": return override
	if main.gen == null: return ""
	if main.cave != null: return "sealed_chamber2" if main.survival.near_station("PEDESTAL") else "union_cave"
	var p: Vector3 = main.player.global_position
	match main.landmarks.area(p):
		"mansion": return "pkmnmansion"
		"ruins": return "relic_castle2"
	if main.features.stalker != null: return "night1_chase1"
	if main.player.surfing: return "waves1"
	var biome: String = main.features.biome_at(p.x, p.z)
	var route: String = PLACE.get(biome, "meadow1")
	if main.clock.is_night() and not biome in ["DESERT", "GRAVEYARD", "VOLCANO", "DEEP_FOREST"]: return "night1"
	if not pick.has(route):
		var list := SourceRouteData.music(route).filter(func(t): return ResourceLoader.exists("res://assets/music/%s.ogg" % t))
		pick[route] = list[randi() % list.size()] if not list.is_empty() else "nature1_render"
	return pick[route]

var target := ""

func _process(delta: float) -> void:
	check -= delta
	if check <= 0.0:
		check = 1.0
		target = _want()
	if target != current:
		# Battles cut in at once; walking between places fades over a second.
		fade = 0.0 if override != "" or current == "" else fade - delta / 1.2
		if fade <= 0.0:
			current = target
			fade = 1.0
			if current == "": player.stop()
			else:
				var st: AudioStreamOggVorbis = load("res://assets/music/%s.ogg" % current)
				st.loop = true
				player.stream = st
				player.play()
	else:
		fade = minf(1.0, fade + delta)
	var vol := float(Options.get_value("music")) / 100.0 * fade * 0.7
	player.volume_db = linear_to_db(maxf(vol, 0.0001))
