class_name DebugMenu
extends CanvasLayer
## The old build's test tools (creature_debug.gd), laid out for a phone:
## four tabs of big buttons instead of one long scrolling column. Hold Start
## (or press F1) to open.

const BIOMES := ["FOREST", "DEEP_FOREST", "SAVANNA", "DESERT", "OASIS", "MOUNTAIN",
	"SNOW", "BEACH", "WOODED_LAKE", "RIVER", "GRAVEYARD", "VOLCANO"]
const MOVE_TEST_FOES := [
	{"name": "Fake Out", "species": "meowscarada", "moves": ["FAKE_OUT"]},
	{"name": "Protects", "species": "kingambit", "moves": ["KINGS_SHIELD", "SPIKY_SHIELD", "BANEFUL_BUNKER", "SILK_TRAP"]},
	{"name": "Taunt/Yawn", "species": "sylveon", "moves": ["TAUNT", "YAWN", "WISH", "AQUA_RING"]},
	{"name": "Snow", "species": "cetitan", "moves": ["HAIL", "SNOWSCAPE", "ICE_SHARD", "TACKLE"]},
	{"name": "U-turn", "species": "lokix", "moves": ["U_TURN", "FIRST_IMPRESSION", "OBSTRUCT", "BURNING_BULWARK"]},
]
const LEAD_TEST_SETS := [
	["U_TURN", "VOLT_SWITCH", "FAKE_OUT", "TAUNT"],
	["KINGS_SHIELD", "SPIKY_SHIELD", "BANEFUL_BUNKER", "YAWN"],
	["WISH", "AQUA_RING", "HAIL", "SNOWSCAPE"],
	["X_SCISSOR", "MOONBLAST", "DRAIN_PUNCH", "FLIP_TURN"],
]
const FIELD_MOVES := ["SURF", "FLY", "RIDE", "FLASH", "HEADBUTT", "DIG", "CUT"]
const WEATHERS := ["natural", "clear", "rain", "snow", "fog"]

var main: Node
var root: Control
var tabs: TabContainer
var info: Label
var status: Label
var flags := {}
var biome_i := 0
var foe_i := 0
var set_i := 0
var field_i := 0
var legend_i := 0
var weather_i := 0
var is_open := false
var rng := RandomNumberGenerator.new()

func setup(m: Node) -> void:
	main = m
	layer = 8
	rng.randomize()
	root = ColorRect.new()
	(root as ColorRect).color = Color(0.05, 0.07, 0.1, 0.92)
	root.anchor_left = 0.18
	root.anchor_right = 0.82
	root.anchor_bottom = 1.0
	root.visible = false
	add_child(root)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12; v.offset_right = -12; v.offset_top = 8; v.offset_bottom = -8
	root.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	info = Label.new()
	info.add_theme_font_size_override("font_size", 20)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	var close := Button.new()
	close.text = "Close"
	close.add_theme_font_size_override("font_size", 24)
	close.custom_minimum_size = Vector2(130, 52)
	close.pressed.connect(toggle)
	top.add_child(close)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 22)
	status.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	v.add_child(status)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_font_size_override("font_size", 24)
	v.add_child(tabs)
	tabs.tab_changed.connect(func(_i): refresh())
	for t in ["World", "Time", "Pokémon", "Battle"]:
		var sc := ScrollContainer.new()
		sc.name = t
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var g := GridContainer.new()
		g.columns = 3
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_theme_constant_override("h_separation", 8)
		g.add_theme_constant_override("v_separation", 8)
		sc.add_child(g)
		tabs.add_child(sc)

func toggle() -> void:
	if main.battle.active: return
	is_open = not is_open
	root.visible = is_open
	if main.menu.is_open: main.menu.toggle()
	main.player.process_mode = Node.PROCESS_MODE_DISABLED if is_open else Node.PROCESS_MODE_INHERIT
	if is_open: refresh()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F1: toggle()

func _say(s: String) -> void:
	status.text = s

func _b(g: GridContainer, text: String, cb: Callable, on := false) -> void:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 22)
	b.custom_minimum_size = Vector2(0, 66)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	for st in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.16, 0.36, 0.2) if on else (Color(0.3, 0.36, 0.48) if st == "pressed" else Color(0.18, 0.22, 0.3))
		box.border_color = Color(0.45, 0.7, 0.95)
		box.set_border_width_all(2)
		box.set_corner_radius_all(8)
		b.add_theme_stylebox_override(st, box)
	b.pressed.connect(func(): cb.call(); refresh())
	g.add_child(b)

func _flag(g: GridContainer, text: String, key: String, apply := Callable()) -> void:
	var on: bool = flags.get(key, false)
	_b(g, "%s: %s" % [text, "ON" if on else "off"], func():
		flags[key] = not on
		if apply.is_valid(): apply.call(not on), on)

func refresh() -> void:
	var p: Vector3 = main.player.global_position
	info.text = "TEST TOOLS   Island %d,%d  (%d, %d)  %s  %s  %d fps" % [main.world_x, main.world_y, p.x, p.z,
		main.features.biome_at(p.x, p.z), main.clock.label(), Engine.get_frames_per_second()]
	var g: GridContainer = tabs.get_child(tabs.current_tab).get_child(0)
	for c in g.get_children(): c.queue_free()
	match tabs.current_tab:
		0: _world(g)
		1: _time(g)
		2: _mons(g)
		3: _battle(g)

func _world(g: GridContainer) -> void:
	_flag(g, "No wild encounters", "no_wild", func(on): if on: for m in main.wild.mons: m.queue_free(); main.wild.mons.clear())
	_flag(g, "No night ghosts", "no_ghosts")
	_flag(g, "Walk through walls", "noclip", func(on): main.player.noclip = on)
	_flag(g, "Fast walk", "fast", func(on): main.player.speed_mult = 3.0 if on else 1.0)
	_flag(g, "Fly (no Pokémon needed)", "fly", func(on):
		main.player.flying = on
		if not on:
			var p: Vector3 = main.player.global_position
			var deep: bool = main.gen.water_depth(p.x, p.z) > Player.WADE_MAX
			main.player.surfing = deep
			main.player.can_surf = main.player.can_surf or deep
			main.player.global_position.y = main.gen.height_at(p.x, p.z) + (0.0 if deep else 0.1))
	_flag(g, "FPS counter", "fps", func(on): Options.set_value("fps_counter", on))
	_b(g, "◀ biome", func(): biome_i = posmod(biome_i - 1, BIOMES.size()))
	_b(g, "Go: " + BIOMES[biome_i].capitalize(), func(): _to_biome(BIOMES[biome_i]))
	_b(g, "biome ▶", func(): biome_i = posmod(biome_i + 1, BIOMES.size()))
	_b(g, "Next biome", func(): biome_i = posmod(biome_i + 1, BIOMES.size()); _to_biome(BIOMES[biome_i]))
	_b(g, "Random spot", _random_spot)
	_b(g, "Spawn point", func(): main.blackout(); _say("At the spawn"))
	_b(g, "Mansion", func(): _to_site("mansion"))
	_b(g, "Ruins", func(): _to_site("ruins"))
	_b(g, "Nearest cave", _to_cave)
	_b(g, "To map edge (surf)", _to_edge)
	_b(g, "New islands: " + ("random" if main.home_type == "" else main.home_type), func():
		var types: Array = [""] + IslandGen.TYPES
		main.home_type = types[(types.find(main.home_type) + 1) % types.size()]
		_say("Next new world uses this type"))
	_b(g, "New world now", func():
		toggle()
		main.world_seed = rng.randi() % 100000
		main.world_x = 0
		main.world_y = 0
		main.save.islands.clear()
		main._start(""))

func _time(g: GridContainer) -> void:
	_b(g, "Day", func(): _set_time(0.3))
	_b(g, "Night", func(): _set_time(0.9))
	_b(g, "+3 hours", func(): main.clock.time += 0.125; _say("+3 hours"))
	_b(g, "+1 day", func(): main.clock.time += 1.0; _say("+1 day"))
	_b(g, "Next season", func(): main.clock.time += 3.0; _say("Season: %d" % main.clock.season()))
	_b(g, "To dusk", func(): _set_time(0.72))
	_b(g, "Weather: " + WEATHERS[weather_i], func():
		weather_i = (weather_i + 1) % WEATHERS.size()
		if weather_i == 0: main.clock.weather_left = 0.0
		else:
			main.clock.weather = WEATHERS[weather_i]
			main.clock.weather_left = 1e9)

func _mons(g: GridContainer) -> void:
	_b(g, "Heal party", func(): main.party.heal_all(); _say("Party healed"))
	_b(g, "Lead +10 levels", _lead_levels)
	_b(g, "Add Gen 9 mon L40", _add_gen9)
	_b(g, "◀ field move", func(): field_i = posmod(field_i - 1, FIELD_MOVES.size()))
	_b(g, "Add: " + FIELD_MOVES[field_i].capitalize(), _add_field)
	_b(g, "field move ▶", func(): field_i = posmod(field_i + 1, FIELD_MOVES.size()))
	_b(g, "Field team (all moves)", _field_team)
	_b(g, "Egg (hatches soon)", func():
		var lead: Dictionary = main.party.lead()
		if lead.is_empty(): return
		var egg := PokemonEcology.egg_record(lead, lead, rng)
		main.party.eggs.append([egg, 15.0])
		_say("Egg added: %s, hatches in 15 m" % egg.species))
	_b(g, "Give 50 materials", func():
		for it in ["LOG", "GRASS", "HARD STONE", "SOFT SAND", "FLOWERS"]: main.survival.give(it, 50)
		for it in ["POKE BALL", "GREAT BALL", "ULTRA BALL", "POTION"]: main.survival.give(it, 20)
		_say("Materials, balls and potions added"))
	_b(g, "Lead test moves", func():
		var lead: Dictionary = main.party.lead()
		if lead.is_empty(): return
		lead.moves = LEAD_TEST_SETS[set_i].duplicate()
		BattleEngine.refill_pp(lead)
		set_i = (set_i + 1) % LEAD_TEST_SETS.size()
		_say("Lead moves: " + ", ".join(lead.moves)))

func _battle(g: GridContainer) -> void:
	_b(g, "Random battle", func(): _fight(_random_species(func(s): return true), rng.randi_range(5, 40)))
	_b(g, "Gen 9 battle", func(): _fight(_random_species(func(s): return main.gen_of(s) == 9), 30))
	_b(g, "Foe: " + String(MOVE_TEST_FOES[foe_i].name), func():
		var f: Dictionary = MOVE_TEST_FOES[foe_i]
		var p := BattleEngine.make_pokemon(f.species, 40, rng)
		p.moves = f.moves.duplicate()
		_start(p)
		foe_i = (foe_i + 1) % MOVE_TEST_FOES.size())
	var legends: Array = Features.Rare.HABITATS.keys().filter(func(s): return PokemonData.texture(s, "front") != null)
	legend_i = posmod(legend_i, legends.size())
	_b(g, "◀ legend", func(): legend_i -= 1)
	_b(g, "Fight " + PokemonData.battle_display_name(legends[legend_i]).capitalize(), func(): _fight(legends[legend_i], Features.Rare.level(legends[legend_i])))
	_b(g, "legend ▶", func(): legend_i += 1)
	_b(g, "Mega Gengar boss", func(): _boss("gengar", 60, "debug", "gengar_mega"))
	_b(g, "Regigigas boss", func(): _boss("regigigas", 70, "debug_gigas"))
	_b(g, "Unown", func():
		var forms := PokemonData.all_species().filter(func(s): return s.begins_with("unown_") and PokemonData.texture(s, "front") != null)
		_fight(forms[rng.randi() % forms.size()], 25))
	_b(g, "Safari encounter", func():
		var keep: Array = main.party.team
		main.party.team = []
		_fight(_random_species(func(s): return true), 10)
		main.party.team = keep)

# --- actions ---------------------------------------------------------------

func _random_species(ok: Callable) -> String:
	var all := PokemonData.all_species().filter(func(s): return ok.call(s) and PokemonData.texture(s, "front") != null and PokemonData.texture(s, "back") != null)
	return all[rng.randi() % all.size()] if not all.is_empty() else "pidgey"

func _start(p: Dictionary, ctx := {}) -> void:
	toggle()
	main.battle.start(p, null, ctx)
	_say("Battle: " + String(p.species).to_upper())

func _fight(species: String, level: int) -> void:
	_start(BattleEngine.make_pokemon(species, level, rng))

func _boss(species: String, level: int, key: String, art := "") -> void:
	main.landmarks.beaten.erase(key)
	_start(BattleEngine.make_pokemon(species, level, rng), {"boss": key, "art": art} if art != "" else {"boss": key})

func _put(x: float, z: float) -> void:
	if main.cave != null: main._leave_cave(false)
	main.player.global_position = Vector3(x, main.gen.height_at(x, z) + 0.3, z)
	main.player.velocity = Vector3.ZERO
	main.camera.global_position = main.player.global_position + main.CAM_OFFSET * main.zoom

func _to_biome(b: String) -> void:
	for n in 4000:
		var x := rng.randf_range(10, IslandGen.SIZE - 10)
		var z := rng.randf_range(10, IslandGen.SIZE - 10)
		if main.gen.water_depth(x, z) > 0.0: continue
		if main.features.biome_at(x, z) == b:
			_put(x, z)
			_say("Went to " + b.capitalize())
			return
	_say("No %s on this island" % b.capitalize())

func _random_spot() -> void:
	for n in 2000:
		var x := rng.randf_range(10, IslandGen.SIZE - 10)
		var z := rng.randf_range(10, IslandGen.SIZE - 10)
		if main.gen.water_depth(x, z) <= 0.0:
			_put(x, z)
			_say("Random spot: " + main.features.biome_at(x, z).capitalize())
			return

func _to_site(name: String) -> void:
	if not main.gen.sites.has(name):
		_say("No %s on this island" % name)
		return
	var c: Vector2i = main.gen.sites[name]
	_put(c.x + 0.5, c.y + (7.5 if name == "mansion" else 0.5))
	_say("At the " + name)

func _to_cave() -> void:
	if main.gen.caves.is_empty():
		_say("No caves here")
		return
	var p: Vector3 = main.player.global_position
	var best: Vector2i = main.gen.caves[0]
	for c in main.gen.caves:
		if Vector2(c).distance_to(Vector2(p.x, p.z)) < Vector2(best).distance_to(Vector2(p.x, p.z)): best = c
	_put(best.x + 0.5, best.y + 2.5)
	_say("At a cave mouth")

func _to_edge() -> void:
	var p: Vector3 = main.player.global_position
	var s := float(IslandGen.SIZE)
	var d := [p.x, s - p.x, p.z, s - p.z]
	var m: int = d.find(d.min())
	var at: Vector3 = [Vector3(4, 0, p.z), Vector3(s - 5, 0, p.z), Vector3(p.x, 0, 4), Vector3(p.x, 0, s - 5)][m]
	main.player.can_surf = true
	main.player.surfing = true
	main.player.global_position = Vector3(at.x, 0.0, at.z)
	main.camera.global_position = main.player.global_position + main.CAM_OFFSET * main.zoom
	_say("At the edge: surf on to cross")

func _set_time(f: float) -> void:
	main.clock.time = floorf(main.clock.time) + f + (1.0 if fmod(main.clock.time, 1.0) > f else 0.0)
	_say("Time set")

func _lead_levels() -> void:
	var lead: Dictionary = main.party.lead()
	if lead.is_empty(): return
	for n in 10:
		if int(lead.level) < 100: BattleEngine.gain_level(lead)
	main.party.changed()
	_say("%s now L%d" % [String(lead.species).to_upper(), lead.level])

func _add_gen9() -> void:
	var s := _random_species(func(x): return main.gen_of(x) == 9)
	_say(main.party.add(BattleEngine.make_pokemon(s, 40, rng)))

func _field_species(move: String) -> String:
	var best := ""
	for s in PokemonData.all_species():
		if PokemonData.texture(s, "front") == null: continue
		if move in FieldMoves.moves_for(s):
			if best == "" or FieldMoves.moves_for(s).size() > FieldMoves.moves_for(best).size(): best = s
	return best

func _add_field() -> void:
	var s := _field_species(FIELD_MOVES[field_i])
	if s == "":
		_say("No Pokémon has " + FIELD_MOVES[field_i])
		return
	_say(main.party.add(BattleEngine.make_pokemon(s, 30, rng)))

func _field_team() -> void:
	main.party.team.clear()
	var got := []
	for mv in FIELD_MOVES:
		if mv in got or main.party.team.size() >= 6: continue
		var s := _field_species(mv)
		if s == "": continue
		main.party.team.append(BattleEngine.make_pokemon(s, 30, rng))
		got.append_array(FieldMoves.moves_for(s))
	main.party.changed()
	_say("Field team: " + ", ".join(main.party.team.map(func(p): return p.species)))

func _process(_d: float) -> void:
	if is_open and Engine.get_process_frames() % 30 == 0:
		var p: Vector3 = main.player.global_position
		info.text = "TEST TOOLS   Island %d,%d  (%d, %d)  %s  %s  %d fps" % [main.world_x, main.world_y, p.x, p.z,
			main.features.biome_at(p.x, p.z), main.clock.label(), Engine.get_frames_per_second()]
