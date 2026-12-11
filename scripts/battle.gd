class_name Battle
extends CanvasLayer
## Wild battles with the 2D build's battle engine and Gen 5 battle art:
## fight with your lead's moves, throw a Poké Ball, or run. Winning gives
## experience (levels, new moves, evolution by level).

var main: Node
var active := false
var wild: Dictionary
var wild_actor: MonActor
var lead: Dictionary
var rng := RandomNumberGenerator.new()
var turn := 1
var busy := false
var box: Control
var text: Label
var enemy_tex: TextureRect
var player_tex: TextureRect
var enemy_bar: Label
var player_bar: Label
var buttons: GridContainer
var ctx := {}             # boss: save key, art: species art, music
var safari := {}          # no team: bait, rock and Safari Balls (source_safari_rules.gd)
const Safari = preload("res://scripts/source_safari_rules.gd")

func setup(m: Node) -> void:
	main = m
	layer = 5
	rng.randomize()
	box = ColorRect.new()
	(box as ColorRect).color = Color(0.86, 0.93, 0.84)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.visible = false
	add_child(box)
	enemy_tex = _sprite(Vector2(0.62, 0.08))
	player_tex = _sprite(Vector2(0.1, 0.34))
	enemy_bar = _label(Vector2(0.06, 0.08))
	player_bar = _label(Vector2(0.56, 0.42))
	var panel := ColorRect.new()
	panel.color = Color(0.16, 0.2, 0.28)
	panel.anchor_top = 0.68; panel.anchor_right = 1.0; panel.anchor_bottom = 1.0
	box.add_child(panel)
	text = Label.new()
	text.anchor_left = 0.03; text.anchor_top = 0.7; text.anchor_right = 0.5; text.anchor_bottom = 0.98
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 28)
	box.add_child(text)
	buttons = GridContainer.new()
	buttons.columns = 3
	buttons.anchor_left = 0.5; buttons.anchor_top = 0.7; buttons.anchor_right = 0.99; buttons.anchor_bottom = 0.98
	box.add_child(buttons)

func _sprite(at: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.anchor_left = at.x; t.anchor_top = at.y; t.anchor_right = at.x + 0.3; t.anchor_bottom = at.y + 0.34
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.add_child(t)
	return t

func _label(at: Vector2) -> Label:
	var l := Label.new()
	l.anchor_left = at.x; l.anchor_top = at.y
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	box.add_child(l)
	return l

## Front art: the first frame when the sheet holds two stacked.
static func front(species: String) -> Texture2D:
	var t := PokemonData.texture(species, "front")
	if t != null and t.get_height() >= t.get_width() * 2:
		var a := AtlasTexture.new()
		a.atlas = t
		a.region = Rect2(0, 0, t.get_width(), t.get_width())
		return a
	return t

func start(record: Dictionary, actor: MonActor, context := {}) -> void:
	ctx = context
	lead = main.party.lead()
	safari = {}
	if lead.is_empty():
		if not main.party.team.is_empty() or ctx.has("boss"):
			if actor != null: actor.queue_free()
			return
		# No Pokémon at all: the old Safari-style encounter.
		safari = Safari.begin(int(PokemonData.info(record.species).get("catch_rate", 45)))
	active = true
	if ctx.has("boss"):
		record.max_hp = int(record.max_hp) * 3
		record.hp = record.max_hp
	var track := "wild_battle"
	if record.species.begins_with("regi"): track = "regi_battle1" if record.species != "regigigas" else "gigas_battle1"
	elif ctx.has("boss") or Features.Rare.HABITATS.has(record.species): track = "gsc-vs-legendary-beasts"
	main.music.battle(String(ctx.get("music", track)))
	wild = record
	wild_actor = actor
	if actor != null: actor.visible = false
	main.menu.seen[PokemonData.canonical_species(wild.species)] = 1
	main.cry(wild.species)
	turn = 1
	main.player.process_mode = Node.PROCESS_MODE_DISABLED
	box.visible = true
	enemy_tex.texture = front(String(ctx.get("art", wild.species)))
	player_tex.texture = null if safari else PokemonData.texture(lead.species, "back")
	_say(("%s attacks!" if ctx.has("boss") else "A wild %s appeared!") % (("MEGA " if ctx.has("art") else "") + _name(wild)))
	_refresh()
	_menu()

func _name(p: Dictionary) -> String:
	return PokemonData.battle_display_name(p.species)

func _refresh() -> void:
	enemy_bar.text = "%s  Lv%d\nHP %d/%d %s" % [_name(wild), wild.level, wild.hp, wild.max_hp, wild.status]
	if safari:
		player_bar.text = "Safari Balls %d" % int(main.survival.bag.get("SAFARI BALL", 0))
		return
	player_bar.text = "%s  Lv%d\nHP %d/%d %s" % [_name(lead), lead.level, lead.hp, lead.max_hp, lead.status]

func _say(s: String) -> void:
	text.text = s

func _menu() -> void:
	for c in buttons.get_children(): c.queue_free()
	if safari:
		_button("Ball", _safari_ball)
		_button("Bait", _safari_throw.bind(true))
		_button("Rock", _safari_throw.bind(false))
		_button("Run", _run)
		return
	for mv in lead.moves:
		_button(String(mv).capitalize(), _fight.bind(mv))
	_button("Bag", _bag)
	if not ctx.has("boss"): _button("Run", _run)

func _bag() -> void:
	for c in buttons.get_children(): c.queue_free()
	var bag: Dictionary = main.survival.bag
	for item in bag:
		if item.ends_with(" BALL"): _button("%s x%d" % [item.capitalize(), bag[item]], _ball.bind(item))
		elif main.menu.ITEM_RULES.has(item): _button("%s x%d" % [item.capitalize(), bag[item]], _item.bind(item))
	_button("Back", _menu)

func _item(item: String) -> void:
	var msg: String = main.menu.use_item(lead, item)
	if msg.begins_with("It won't"):
		_say(msg)
		return
	busy = true
	main.survival.take(item)
	await _pause(msg)
	await _enemy_turn()

func _button(label: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.add_theme_font_size_override("font_size", 24)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func(): if not busy: cb.call())
	buttons.add_child(b)

func _pause(s: String) -> void:
	_say(s)
	_refresh()
	await get_tree().create_timer(1.1).timeout

func _fight(mv: String) -> void:
	busy = true
	var ai := BattleEngine.choose_ai_action(wild, [lead], [], {}, rng)
	var enemy_move: String = ai.get("move", "TACKLE")
	var first := BattleEngine.player_moves_first(lead, mv, wild, enemy_move, rng)
	var order := [[lead, wild, mv], [wild, lead, enemy_move]]
	if not first: order.reverse()
	for o in order:
		if o[0].hp <= 0 or o[1].hp <= 0: continue
		var r := BattleEngine.use_move(o[0], o[1], o[2], rng)
		await _pause(String(r.get("message", "")))
		if r.get("effectiveness", 1.0) > 1.0: await _pause("It's super effective!")
		elif r.get("effectiveness", 1.0) < 1.0 and r.get("effectiveness", 1.0) > 0.0: await _pause("It's not very effective...")
	for p in [lead, wild]:
		if p.hp > 0:
			var m := BattleEngine.end_turn(p, {}, wild if p == lead else lead, rng)
			if m != "": await _pause(m)
	turn += 1
	await _after()

func _after() -> void:
	if wild.hp <= 0:
		await _pause("The wild %s fainted!" % _name(wild))
		var exp := BattleEngine.experience_reward(wild)
		await _pause("%s gained %d EXP." % [_name(lead), exp])
		main.sfx("xp-gain1")
		for m in BattleEngine.grant_experience(lead, exp):
			if "grew to" in m: main.sfx("xp-levelup1")
			await _pause(m)
		main.party.changed()
		_end(true)
		return
	if lead.hp <= 0:
		await _pause("%s fainted!" % _name(lead))
		var next: Dictionary = main.party.lead()
		if next.is_empty():
			await _pause("You have no Pokémon left... You rushed back to safety.")
			main.party.heal_all()
			main.blackout()
			_end(false)
			return
		lead = next
		player_tex.texture = PokemonData.texture(lead.species, "back")
		await _pause("Go, %s!" % _name(lead))
	busy = false
	_menu()

func _ball(ball := "POKE BALL") -> void:
	if not main.survival.take(ball):
		_say("No %s left. Craft balls from apricorns at a campfire." % ball.capitalize())
		return
	busy = true
	await _pause("You threw a %s!" % ball)
	var night: bool = main.clock.is_night() or main.cave != null
	var rate := SourceBattleRules.ball_rate(wild, lead, ball, {"turn": turn, "night": night, "dark": night,
		"surfing": main.player.surfing, "fishing": wild_actor == null})
	if ball == "MASTER BALL": rate = 255
	var threshold := SourceBattleRules.catch_threshold(wild, rate)
	if rng.randi_range(0, 255) <= threshold:
		main.sfx("catch_fanfare")
		main.menu.caught[PokemonData.canonical_species(wild.species)] = 1
		wild["pokeball"] = ball
		await _pause("Gotcha! %s was caught!" % _name(wild))
		await _pause(main.party.add(wild))
		_end(true)
		return
	await _pause("Oh no! It broke free!")
	await _enemy_turn()

func _enemy_turn() -> void:
	var ai := BattleEngine.choose_ai_action(wild, [lead], [], {}, rng)
	var r := BattleEngine.use_move(wild, lead, ai.get("move", "TACKLE"), rng)
	await _pause(String(r.get("message", "")))
	turn += 1
	await _after()

func _safari_throw(bait: bool) -> void:
	busy = true
	if bait: Safari.bait(safari, rng.randi_range(1, 5))
	else: Safari.rock(safari, rng.randi_range(1, 5))
	await _pause("You threw %s!" % ("some bait" if bait else "a rock"))
	await _safari_turn()

func _safari_ball() -> void:
	var ball := "SAFARI BALL" if int(main.survival.bag.get("SAFARI BALL", 0)) > 0 else "POKE BALL"
	if not main.survival.take(ball):
		_say("No balls left! Craft some, or run.")
		return
	busy = true
	await _pause("You threw a %s!" % ball.capitalize())
	var shakes := Safari.catch_outcome(int(safari.rate), 0, rng.randi_range(0, 255))
	if shakes < 0:
		main.sfx("catch_fanfare")
		main.menu.caught[PokemonData.canonical_species(wild.species)] = 1
		wild["pokeball"] = ball
		await _pause("Gotcha! %s was caught!" % _name(wild))
		await _pause(main.party.add(wild))
		_end(true)
		return
	await _pause(["It broke free!", "Aww! It appeared to be caught!", "Aargh! Almost had it!", "Shoot! It was so close too!"][clampi(shakes, 0, 3)])
	await _safari_turn()

func _safari_turn() -> void:
	var mood := Safari.mood(safari)
	if mood != "": await _pause("The wild %s is %s!" % [_name(wild), mood])
	var speed := int((wild.get("stats", {}) as Dictionary).get("speed", 50))
	if rng.randi_range(0, 255) < Safari.flee_threshold(speed, safari):
		await _pause("The wild %s ran away!" % _name(wild))
		_end(false)
		return
	busy = false
	_menu()

func _run() -> void:
	busy = true
	await _pause("Got away safely!")
	if wild_actor != null and is_instance_valid(wild_actor):
		wild_actor.visible = true
		wild_actor.position += (wild_actor.position - main.player.global_position).normalized() * 3.0
		main.wild.mons.append(wild_actor)
		wild_actor = null
	_end(false)

func _end(won: bool) -> void:
	if ctx.has("boss") and won: main.landmarks.beaten[ctx.boss] = true
	main.music.battle("")
	if wild_actor != null and is_instance_valid(wild_actor): wild_actor.queue_free()
	wild_actor = null
	box.visible = false
	busy = false
	active = false
	main.player.process_mode = Node.PROCESS_MODE_INHERIT
	main.party.changed()
