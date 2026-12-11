class_name Survival
extends Node
## Gathering, a bag and building, with the 2D game's own items and recipes:
## cut trees for logs, pull tall grass, break rocks for hard stone; craft a
## torch, campfire, storage box or fence and set it down in front of you.

const RECIPES := [
	["TORCH", {"LOG": 1, "GRASS": 1}, "torch1", false],
	["CAMPFIRE", {"LOG": 4, "GRASS": 2}, "campfire1", true],
	["STORAGE BOX", {"LOG": 2}, "chest1", true],
	["FENCE", {"LOG": 1, "GRASS": 1}, "fence1", true],
]
const DIRS := [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(1, 0, 0)]

var main: Node
var bag := {}
var bag_label: Label
var panel: VBoxContainer
var placed: Node3D

func setup(layer: CanvasLayer, m: Node) -> void:
	main = m
	bag_label = Label.new()
	bag_label.position = Vector2(12, 40)
	bag_label.add_theme_font_size_override("font_size", 22)
	bag_label.add_theme_color_override("font_outline_color", Color.BLACK)
	bag_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(bag_label)
	for b in [["Act", -200, act], ["Craft", -390, func(): panel.visible = not panel.visible]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.add_theme_font_size_override("font_size", 30)
		btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		btn.position = Vector2(b[1], -110)
		btn.size = Vector2(170, 90)
		btn.pressed.connect(b[2])
		layer.add_child(btn)
	panel = VBoxContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	panel.position = Vector2(-430, -150)
	panel.visible = false
	for r in RECIPES:
		var btn := Button.new()
		var cost := ", ".join(r[1].keys().map(func(k): return "%d %s" % [r[1][k], k.to_lower()]))
		btn.text = "%s  (%s)" % [r[0].capitalize(), cost]
		btn.add_theme_font_size_override("font_size", 24)
		btn.custom_minimum_size = Vector2(410, 64)
		btn.pressed.connect(craft.bind(r))
		panel.add_child(btn)
	layer.add_child(panel)
	_show()

func reset_world(root: Node3D) -> void:
	placed = Node3D.new()
	root.add_child(placed)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_E: act()
		if e.keycode == KEY_C: panel.visible = not panel.visible

func _front() -> Vector3:
	var p: Player = main.player
	return p.global_position + DIRS[p.facing] * 1.0

func act() -> void:
	# Rest by a campfire: the team is healed.
	if placed != null:
		for n in placed.get_children():
			if n is OmniLight3D and n.omni_range > 6.0 and n.position.distance_to(main.player.global_position) < 2.5:
				main.party.heal_all()
				main.status.text = "Your team rested by the fire."
				get_tree().create_timer(1.5).timeout.connect(func(): main.status.text = "")
				return
	var got: String = Flora.take(_front(), 1.3)
	if got == "": return
	var item := ""
	var n := 1
	if got.contains("tree") or got.contains("palm") or got.begins_with("bamboo") or got.contains("stump"):
		item = "LOG"; n = 1 if got.begins_with("bamboo") or got.contains("stump") else 2
	elif got in ["tall_tuft", "reed_flower1", "swamp_cattail1", "bush2_color", "bush_savanna1"]:
		item = "GRASS"
	elif got.contains("rock") or got.contains("boulder"):
		item = "HARD STONE"
	if item != "":
		bag[item] = bag.get(item, 0) + n
	_show()

func craft(r: Array) -> void:
	for k in r[1]:
		if bag.get(k, 0) < r[1][k]:
			main.status.text = "Need %d %s" % [r[1][k], k.to_lower()]
			get_tree().create_timer(1.5).timeout.connect(func(): main.status.text = "")
			return
	for k in r[1]: bag[k] -= r[1][k]
	_place(r)
	panel.visible = false
	_show()

func _place(r: Array) -> void:
	var p := _front()
	p.y = main.ground_y(p.x, p.z)
	var tex: Texture2D = load("res://assets/build/%s.png" % r[2])
	var quad := QuadMesh.new()
	quad.size = Vector2(tex.get_width(), tex.get_height()) * Flora.PX
	quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sprite.gdshader")
	m.set_shader_parameter("tex", tex)
	mi.material_override = m
	mi.position = p
	placed.add_child(mi)
	if r[0] in ["TORCH", "CAMPFIRE"]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.35)
		l.omni_range = 5.0 if r[0] == "TORCH" else 8.0
		l.light_energy = 1.5
		l.position = p + Vector3(0, 0.8, 0)
		placed.add_child(l)
	if r[3]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.9, 1.2, 0.9)
		cs.shape = box
		body.position = p + Vector3(0, 0.6, 0)
		body.add_child(cs)
		placed.add_child(body)

func _show() -> void:
	var parts := []
	for k in bag:
		if bag[k] > 0: parts.append("%s %d" % [k.capitalize(), bag[k]])
	bag_label.text = "Bag: " + (", ".join(parts) if parts else "empty")
