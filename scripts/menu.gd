class_name GameMenu
extends CanvasLayer
## The game menu: Team, Bag, Craft, Field moves, Pokédex.

const ItemData = preload("res://scripts/item_data.gd")
const ITEM_RULES := {
	"POTION": {"kind": "heal", "amount": 20}, "SUPER POTION": {"kind": "heal", "amount": 50},
	"HYPER POTION": {"kind": "heal", "amount": 200}, "MAX POTION": {"kind": "heal", "amount": 99999},
	"FULL RESTORE": {"kind": "full_restore"}, "RAGECANDYBAR": {"kind": "heal", "amount": 20},
	"FULL HEAL": {"kind": "status", "status": "ANY"}, "ANTIDOTE": {"kind": "status", "status": "POISON"},
	"BURN HEAL": {"kind": "status", "status": "BURN"}, "ICE HEAL": {"kind": "status", "status": "FREEZE"},
	"AWAKENING": {"kind": "status", "status": "SLEEP"}, "PARLYZ HEAL": {"kind": "status", "status": "PARALYSIS"},
	"LUM BERRY": {"kind": "status", "status": "ANY"}, "PECHA BERRY": {"kind": "status", "status": "POISON"},
	"CHERI BERRY": {"kind": "status", "status": "PARALYSIS"}, "ASPEAR BERRY": {"kind": "status", "status": "FREEZE"},
	"CHESTO BERRY": {"kind": "status", "status": "SLEEP"}, "RAWST BERRY": {"kind": "status", "status": "BURN"},
	"BERRY JUICE": {"kind": "heal", "amount": 20}, "MOOMOO MILK": {"kind": "heal", "amount": 100},
	"REVIVE": {"kind": "revive", "fraction": 0.5}, "MAX REVIVE": {"kind": "revive", "fraction": 1.0}}
const FIELD_ORDER := ["SURF", "RIDE", "FLY", "FLASH", "CUT", "SMASH", "HEADBUTT", "DIG"]

var main: Node
var is_open := false
var wipe_armed := false
var root: Control
var tabs: TabContainer
var pending_item := ""      # item waiting for a Pokémon to use it on
var seen := {}
var caught := {}

func setup(m: Node) -> void:
	main = m
	layer = 4
	root = ColorRect.new()
	(root as ColorRect).color = Color(0.1, 0.12, 0.18, 0.94)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	tabs = TabContainer.new()
	tabs.set_anchors_preset(Control.PRESET_FULL_RECT)
	tabs.offset_left = 20; tabs.offset_top = 16; tabs.offset_right = -20; tabs.offset_bottom = -16
	tabs.add_theme_font_size_override("font_size", 26)
	root.add_child(tabs)
	for t in ["Team", "Bag", "Craft", "Field", "Pokédex", "Map", "Options"]:
		var sc := ScrollContainer.new()
		sc.name = t
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(box)
		tabs.add_child(sc)
	var close := Button.new()
	close.text = "Close"
	close.add_theme_font_size_override("font_size", 26)
	close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close.position = Vector2(-380, 12)
	close.size = Vector2(150, 54)
	close.pressed.connect(toggle)
	root.add_child(close)
	tabs.tab_changed.connect(func(_i): refresh())

func toggle() -> void:
	if main.battle.active: return
	is_open = not is_open
	root.visible = is_open
	pending_item = ""
	main.player.process_mode = Node.PROCESS_MODE_DISABLED if is_open else Node.PROCESS_MODE_INHERIT
	if is_open: refresh()

func _box(i: int) -> VBoxContainer:
	return tabs.get_child(i).get_child(0)

func _clear(b: VBoxContainer) -> void:
	for c in b.get_children(): c.queue_free()

func _row(b: VBoxContainer, text: String, buttons: Array = [], icon: Texture2D = null) -> void:
	var row := HBoxContainer.new()
	if icon != null:
		var t := TextureRect.new()
		t.texture = icon
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.custom_minimum_size = Vector2(72, 72)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(t)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 24)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	for bt in buttons:
		var btn := Button.new()
		btn.text = bt[0]
		btn.add_theme_font_size_override("font_size", 24)
		btn.custom_minimum_size = Vector2(130, 60)
		btn.disabled = bt.size() > 2 and bt[2] == false
		btn.pressed.connect(bt[1])
		row.add_child(btn)
	b.add_child(row)

func refresh() -> void:
	match tabs.current_tab:
		0: _team()
		1: _bag()
		2: _craft()
		3: _field()
		4: _dex()
		5: _map()
		6: _options()

func _team() -> void:
	var b := _box(0)
	_clear(b)
	if pending_item != "": _row(b, "Use %s on which Pokémon?" % pending_item.capitalize(), [["Cancel", func(): pending_item = ""; refresh()]])
	var team: Array = main.party.team
	for n in team.size():
		var p: Dictionary = team[n]
		var text := "%s  Lv%d  HP %d/%d %s\n%s" % [PokemonData.battle_display_name(p.species), p.level, p.hp, p.max_hp, p.status,
			", ".join(p.moves.map(func(mv): return String(mv).capitalize()))]
		var btns := []
		if pending_item != "": btns.append(["Use", _use_on.bind(n)])
		else:
			if n > 0: btns.append(["Lead", func(): team.push_front(team.pop_at(n)); main.party.changed(); refresh()])
			btns.append(["Release", func(): if team.size() > 1: team.remove_at(n); main.party.changed(); refresh()])
		_row(b, text, btns, PokemonData.texture(p.species, "front"))
	for e in main.party.eggs:
		_row(b, "Egg — %d steps to go" % int(e[1]), [], load("res://assets/mon/egg.png") if ResourceLoader.exists("res://assets/mon/egg.png") else null)
	if not main.party.boxed.is_empty():
		_row(b, "Box: %d Pokémon" % main.party.boxed.size())
		for n in main.party.boxed.size():
			var p: Dictionary = main.party.boxed[n]
			_row(b, "%s Lv%d" % [PokemonData.battle_display_name(p.species), p.level],
				[["Take", func(): if team.size() < 6: team.append(main.party.boxed.pop_at(n)); main.party.changed(); refresh()]])

func _bag() -> void:
	var b := _box(1)
	_clear(b)
	var bag: Dictionary = main.survival.bag
	var names := bag.keys()
	names.sort_custom(func(x, y): return ItemData.pocket_for(x) < ItemData.pocket_for(y) or (ItemData.pocket_for(x) == ItemData.pocket_for(y) and x < y))
	if names.is_empty(): _row(b, "Your bag is empty.")
	for item in names:
		var usable: bool = ITEM_RULES.has(item) or ItemData.is_evolution_item(item) or item in ["RARE CANDY", "REPEL", "MAX REPEL"]
		var btns := []
		if Features.FOSSILS.has(item): btns.append(["Revive", func(): main.features.revive(item); refresh()])
		if item.ends_with(" APRICORN") or item == "MIRACLE SEED":
			btns.append(["Plant", func(): toggle(); main.features.plant(item, main.survival._front())])
		if item == "SLEEPING BAG":
			btns.append(["Sleep", func():
				toggle()
				main.party.heal_all()
				if main.clock.is_night(): main.clock.time = floorf(main.clock.time + 0.25) + 0.27
				main.survival.toast("You slept. Your team is rested.")])
		if item == "ESCAPE ROPE":
			btns.append(["Use", func():
				main.survival.take(item)
				toggle()
				main.blackout()
				main.survival.toast("You found your way back to the shore.")])
		if usable: btns.append(["Use", func():
			if item in ["REPEL", "MAX REPEL"]:
				main.survival.take(item)
				main.wild.repel = 120.0 if item == "REPEL" else 250.0
				main.survival.toast("Wild Pokémon will keep away for a while.")
				refresh()
			else:
				pending_item = item
				tabs.current_tab = 0])
		btns.append(["Drop", func(): main.survival.take(item); refresh()])
		_row(b, "%s  x%d\n%s" % [item.capitalize(), bag[item], ItemData.description(item)], btns)

func _use_on(n: int) -> void:
	var p: Dictionary = main.party.team[n]
	var item := pending_item
	var msg := ""
	if ItemData.is_evolution_item(item):
		msg = BattleEngine.evolve_with_item(p, item)
		if msg == "": msg = "It won't have any effect."
	elif item == "RARE CANDY":
		var r := BattleEngine.gain_level(p)
		msg = "%s grew to level %d!" % [PokemonData.battle_display_name(p.species), p.level]
		if r.has("messages"): for m in r.messages: msg += "\n" + String(m)
	else:
		msg = use_item(p, item)
	if not msg.begins_with("It won't"): main.survival.take(item)
	pending_item = ""
	main.party.changed()
	main.survival.toast(msg)
	refresh()

## Medicine on one Pokémon; returns the message.
func use_item(p: Dictionary, item: String) -> String:
	var r: Dictionary = ITEM_RULES.get(item, {})
	var name := PokemonData.battle_display_name(p.species)
	match String(r.get("kind", "")):
		"heal", "full_restore":
			if p.hp <= 0 or (p.hp >= p.max_hp and (r.kind == "heal" or p.status == "")): return "It won't have any effect."
			var before: int = p.hp
			p.hp = mini(p.max_hp, p.hp + int(r.get("amount", 99999)))
			if r.kind == "full_restore": p.status = ""
			return "%s recovered %d HP." % [name, p.hp - before]
		"status":
			if p.status == "" or (r.status != "ANY" and p.status != r.status): return "It won't have any effect."
			p.status = ""
			return "%s was cured." % name
		"revive":
			if p.hp > 0: return "It won't have any effect."
			p.hp = maxi(1, int(p.max_hp * float(r.fraction)))
			return "%s was revived!" % name
	return "It won't have any effect."

func _craft() -> void:
	var b := _box(2)
	_clear(b)
	var where := "Crafting here"
	if main.survival.near_station("CAMPFIRE"): where += " (campfire)"
	if main.survival.near_station("KILN"): where += " (kiln)"
	_row(b, where + ". Stand by a campfire or kiln for more recipes.")
	for r in main.survival.recipes():
		var cost := ", ".join(r.cost.keys().map(func(k): return "%d %s" % [r.cost[k], String(k).to_lower()]))
		_row(b, "%s\n%s" % [String(r.get("display_name", r.name)).capitalize(), cost],
			[["Craft", func(): main.survival.craft(r); refresh(), main.survival.can_craft(r)]])

func field_moves() -> Array:
	var have := []
	for p in main.party.team:
		for mv in FieldMoves.moves_for(p.species):
			if not mv in have: have.append(mv)
	return FIELD_ORDER.filter(func(m): return m in have)

func _field() -> void:
	var b := _box(3)
	_clear(b)
	var moves := field_moves()
	if moves.is_empty(): _row(b, "No one on your team knows a field move.")
	for mv in moves:
		match mv:
			"SURF": _row(b, "Surf: cross deep water. Walk into it.", [["On" if not main.player.can_surf else "Off", func(): main.player.can_surf = not main.player.can_surf; refresh()]])
			"RIDE": _row(b, "Ride: move faster on land.", [["On" if not main.player.riding else "Off", func(): main.player.riding = not main.player.riding; refresh()]])
			"FLY": _row(b, "Fly: back to where you arrived.", [["Fly", func(): toggle(); main.blackout()]])
			"FLASH": _row(b, "Flash: light up the dark.", [["On" if main.clock.flash == 0.0 else "Off", func(): main.clock.flash = 1.0 - main.clock.flash; refresh()]])
			"HEADBUTT", "DIG":
				_row(b, "%s: Act %s." % [mv.capitalize(), "shakes trees" if mv == "HEADBUTT" else "digs the ground"],
					[["On" if main.survival.mode != mv else "Off", func(): main.survival.mode = "" if main.survival.mode == mv else mv; refresh()]])
			_: _row(b, "%s: gather with Act." % mv.capitalize())

func _map() -> void:
	var b := _box(5)
	_clear(b)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 560)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_child(holder)
	var t := TextureRect.new()
	t.texture = main.map_tex
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = Vector2(560, 560)
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.add_child(t)
	var scale := 560.0 / IslandGen.SIZE
	var mark := func(at: Vector2, c: Color, text: String) -> void:
		var l := Label.new()
		l.text = text
		l.add_theme_font_size_override("font_size", 34 if text == "▲" else 22)
		l.add_theme_color_override("font_color", c)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 10 if text == "▲" else 5)
		l.position = at * scale - (Vector2(12, 22) if text == "▲" else Vector2(7, 15))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(l)
	var p: Vector3 = main.player.global_position if main.cave == null else main.cave_door
	mark.call(Vector2(p.x, p.z), Color(1, 0.15, 0.15), "▲")
	for w in main.waypoints: mark.call(w[1], Color(1, 0.95, 0.4), w[0])
	t.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Options.get_value("map_waypoint"):
			var letters := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
			main.waypoints.append([letters[main.waypoints.size() % 26], e.position / scale])
			refresh())
	_row(b, "%s — island %d, %d. The red ▲ is you, dark dots are caves. Tap to set a marker. Surf past the edge to reach the next island." % [main.region_name(), main.world_x, main.world_y])
	for n in main.waypoints.size():
		var w: Array = main.waypoints[n]
		_row(b, "Marker %s  (%d, %d)" % [w[0], w[1].x, w[1].y], [["Delete", func(): main.waypoints.remove_at(n); refresh()]])

func _options() -> void:
	var b := _box(6)
	_clear(b)
	var toggle := func(key: String, label: String) -> void:
		_row(b, label, [["On" if Options.get_value(key) else "Off", func(): Options.set_value(key, not Options.get_value(key)); main.apply_options(); refresh()]])
	for vol in [["sound", "Sound volume"], ["music", "Music volume"], ["cries", "Cry volume"]]:
		var k: String = vol[0]
		_row(b, "%s: %d%%" % [vol[1], Options.get_value(k)], [["-", func(): Options.set_value(k, maxi(0, int(Options.get_value(k)) - 10)); main.apply_options(); refresh()],
			["+", func(): Options.set_value(k, mini(100, int(Options.get_value(k)) + 10)); main.apply_options(); refresh()]])
	toggle.call("minimap", "Minimap")
	toggle.call("fps_counter", "FPS counter")
	toggle.call("auto_run", "Always run")
	toggle.call("map_waypoint", "Map markers")
	toggle.call("weather_events", "Weather")
	toggle.call("shiny_sparkles", "Shiny sparkles")
	var speed: float = Options.get_value("game_speed")
	_row(b, "Game speed: x%s" % speed, [["Change", func():
		var i := Options.GAME_SPEEDS.find(speed)
		Options.set_value("game_speed", Options.GAME_SPEEDS[(i + 1) % Options.GAME_SPEEDS.size()])
		main.apply_options(); refresh()]])
	_row(b, "Game saves by itself every 30 seconds.", [["Save now", func(): main.save.save(); main.survival.toast("Saved.")]])
	_row(b, "Start a new world (deletes this save)." if not wipe_armed else "Tap again to delete your save and start over.",
		[["New world" if not wipe_armed else "Yes, delete", func():
			if wipe_armed:
				SaveGame.wipe()
				main.get_tree().reload_current_scene()
			else:
				wipe_armed = true
				refresh()]])

func _dex() -> void:
	var b := _box(4)
	_clear(b)
	_row(b, "Seen %d   Caught %d" % [seen.size(), caught.size()])
	var names := caught.keys()
	names.sort_custom(func(x, y): return int(PokemonData.info(x).get("dex", 0)) < int(PokemonData.info(y).get("dex", 0)))
	for s in names:
		_row(b, "#%03d %s" % [int(PokemonData.info(s).get("dex", 0)), PokemonData.battle_display_name(s)], [], PokemonData.texture(s, "front"))
