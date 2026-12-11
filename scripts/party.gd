class_name Party
extends Node
## Your team (up to six) and a box for the rest. The first healthy one
## follows you around.

var main: Node
var team: Array = []
var boxed: Array = []
var eggs: Array = []      # [egg record, metres left to walk]
var follower: MonActor
var label: Label
var trail: Array[Vector3] = []
var had_surf := false

func needs_heal() -> bool:
	for p in team:
		if p.hp < p.max_hp or p.status != "": return true
	return false

func setup(layer: CanvasLayer, m: Node) -> void:
	main = m
	label = Label.new()
	label.position = Vector2(12, 72)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	layer.add_child(label)

func choose_starter(layer: CanvasLayer) -> void:
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_CENTER)
	row.position = Vector2(-330, -60)
	for s in ["bulbasaur", "charmander", "squirtle"]:
		var b := Button.new()
		b.text = PokemonData.battle_display_name(s).capitalize()
		b.icon = PokemonData.texture(s, "front")
		b.add_theme_font_size_override("font_size", 26)
		b.custom_minimum_size = Vector2(210, 150)
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = true
		b.pressed.connect(func():
			team.append(BattleEngine.make_pokemon(s, 5))
			main.survival.bag["POKE BALL"] = 10
			main.survival._show()
			row.queue_free()
			changed())
		row.add_child(b)
	layer.add_child(row)

func lead() -> Dictionary:
	for p in team:
		if p.hp > 0: return p
	return {}

func add(p: Dictionary) -> String:
	BattleEngine.reset_battle_state(p)
	if team.size() < 6:
		team.append(p)
		changed()
		return "%s joined your team." % PokemonData.battle_display_name(p.species)
	boxed.append(p)
	return "%s was sent to the box." % PokemonData.battle_display_name(p.species)

func heal_all() -> void:
	for p in team:
		p.hp = p.max_hp
		p.status = ""
		BattleEngine.reset_battle_state(p)
		BattleEngine.refill_pp(p)
	changed()

func changed() -> void:
	var parts := []
	for p in team: parts.append("%s %d/%d" % [PokemonData.battle_display_name(p.species).capitalize(), p.hp, p.max_hp])
	label.text = "Team: " + ("  ".join(parts) if parts else "none")
	var l := lead()
	if follower != null and is_instance_valid(follower) and (l.is_empty() or follower.record.species != l.species):
		follower.queue_free()
		follower = null
	if not l.is_empty() and follower == null:
		follower = MonActor.new()
		main.add_child(follower)
		follower.setup(l)
		follower.speed = 7.0
		follower.position = main.player.global_position
		trail.clear()
	if follower != null: follower.record = l
	var surf := false
	for p in team:
		if "SURF" in FieldMoves.moves_for(p.species): surf = true
	if not surf: main.player.can_surf = false
	elif not main.player.can_surf and not had_surf: main.player.can_surf = true
	had_surf = surf

func _process(delta: float) -> void:
	if follower == null or not is_instance_valid(follower): return
	var p: Vector3 = main.player.global_position
	if trail.is_empty() or trail[-1].distance_to(p) > 0.4: trail.append(p)
	while trail.size() > 4: trail.pop_front()
	var goal: Vector3 = trail[0]
	if follower.position.distance_to(p) > 12.0: follower.position = p
	follower.speed = 7.0 if follower.position.distance_to(p) > 2.0 else 4.0
	follower.step_to(goal if follower.position.distance_to(p) > 1.3 else follower.position, delta, main.ground_y)
