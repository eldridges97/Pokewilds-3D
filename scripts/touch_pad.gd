class_name TouchPad
extends Control
## The 2D build's on-screen gamepad (same art and layout): stick and D-pad
## move, A acts, B closes, X runs, Y Pokédex, Start menu, Select map,
## LB/RB zoom out/in, LT field moves, RT bag. Each finger belongs to one
## control, so moving while pressing A never zooms.

const DESIGN := Vector2(320, 180)
const LAYOUT := {
	"LeftStick": Rect2(40, 80, 40, 40), "DPad": Rect2(88, 127, 36, 36),
	"X": Rect2(253, 76, 24, 24), "Y": Rect2(229, 100, 24, 24),
	"A": Rect2(277, 100, 24, 24), "B": Rect2(253, 124, 24, 24),
	"L1": Rect2(42, 33, 24, 18), "L2": Rect2(25, 55, 18, 24),
	"R1": Rect2(269, 33, 24, 18), "R2": Rect2(291, 55, 18, 24),
	"Select": Rect2(272, 8, 18, 16), "Start": Rect2(298, 8, 18, 16),
}
## Shown while a menu is open: just what closes or switches it.
const MENU_ONLY := ["B", "Start", "Select", "Y", "L2", "R2"]

var main: Node
var value := Vector2.ZERO          # movement, -1..1
var run := false                   # X held
var owners := {}                   # finger -> control name
var moves := {}                    # finger -> vector
var held := {}                     # control name -> true
var tex := {}
var knob: Texture2D = load("res://assets/touch_ui/stick_knob.svg")
var k := 4.0                       # design px -> screen px
var start_down := -1               # msec Start went down (hold it for the test tools)
const HOLD_MSEC := 600

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in LAYOUT:
		for s in ["dark", "pressed"]:
			tex[n + s] = load("res://assets/touch_ui/%s_%s.svg" % [n, s])

## Screen rect of a control: left half anchored left, right half anchored right.
func rect_of(n: String) -> Rect2:
	var r: Rect2 = LAYOUT[n]
	var vp := get_viewport_rect().size
	k = vp.y / DESIGN.y
	var x := r.position.x * k if r.position.x < 160 else vp.x - (DESIGN.x - r.position.x) * k
	return Rect2(Vector2(x, r.position.y * k), r.size * k)

func _shown(n: String) -> bool:
	if main == null: return true
	if main.battle != null and main.battle.active: return false
	if main.debug != null and main.debug.is_open: return n in ["B", "Start"]
	if main.menu != null and main.menu.is_open: return n in MENU_ONLY
	return true

func _process(_d: float) -> void:
	queue_redraw()
	if start_down >= 0 and Time.get_ticks_msec() - start_down >= HOLD_MSEC:
		start_down = -1
		main.debug.toggle()

func _draw() -> void:
	for n in LAYOUT:
		if not _shown(n): continue
		var r := rect_of(n)
		draw_texture_rect(tex[n + ("pressed" if held.has(n) else "dark")], r, false, Color(1, 1, 1, 0.78))
		if n == "LeftStick" and held.has(n):
			var ks := r.size * 0.36
			draw_texture_rect(knob, Rect2(r.get_center() + value * r.size * 0.23 - ks * 0.5, ks), false)

func _over(p: Vector2) -> bool:
	for n in LAYOUT:
		if _shown(n) and rect_of(n).grow(2.0 * k).has_point(p): return true
	return false

func _input(e: InputEvent) -> void:
	# Mouse events faked from touches must not reach buttons under the pad.
	if e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION:
		if (e is InputEventMouseButton and _over(e.position)) or owners.size() > 0 and e is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenTouch:
		_touch(e.index, e.position, e.pressed and not e.canceled)
	elif e is InputEventScreenDrag and owners.has(e.index):
		_drag(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		_touch(-1, e.position, e.pressed)
	elif e is InputEventMouseMotion and owners.has(-1) and e.device != InputEvent.DEVICE_ID_EMULATION:
		_drag(-1, e.position)

func _touch(i: int, p: Vector2, down: bool) -> void:
	if not down:
		if not owners.has(i): return
		var n: String = owners[i]
		owners.erase(i)
		moves.erase(i)
		if not owners.values().has(n):
			held.erase(n)
			if n == "X": run = false
			if n == "Start" and start_down >= 0:
				start_down = -1
				if main.debug.is_open: main.debug.toggle()
				else: main.menu.toggle()
		_sum()
		get_viewport().set_input_as_handled()
		return
	var pick := ""
	var best := INF
	for n in LAYOUT:
		if not _shown(n): continue
		var r := rect_of(n)
		if r.grow(2.0 * k).has_point(p) and r.get_center().distance_squared_to(p) < best:
			best = r.get_center().distance_squared_to(p)
			pick = n
	if pick == "": return
	get_viewport().set_input_as_handled()
	owners[i] = pick
	if pick in ["LeftStick", "DPad"]:
		_drag(i, p)
		return
	if held.has(pick): return
	held[pick] = true
	_press(pick)

func _drag(i: int, p: Vector2) -> void:
	var n: String = owners[i]
	if not n in ["LeftStick", "DPad"]: return
	var r := rect_of(n)
	var v := ((p - r.get_center()) / (r.size * 0.5)).limit_length()
	if v.length() < 0.18: v = Vector2.ZERO
	elif n == "DPad": v = Vector2(signf(v.x), 0) if absf(v.x) > absf(v.y) else Vector2(0, signf(v.y))
	held[n] = true
	moves[i] = v
	_sum()

func _sum() -> void:
	value = Vector2.ZERO
	for i in moves: value += moves[i]
	value = value.limit_length()
	if not moves.keys().any(func(i): return owners.get(i, "") == "LeftStick"): held.erase("LeftStick")
	if not moves.keys().any(func(i): return owners.get(i, "") == "DPad"): held.erase("DPad")

func _tab(t: int) -> void:
	if not main.menu.is_open: main.menu.toggle()
	main.menu.tabs.current_tab = t

func _press(n: String) -> void:
	match n:
		"A": main.survival.act()
		"B":
			if main.debug.is_open: main.debug.toggle()
			elif main.menu.is_open: main.menu.toggle()
		"X": run = true
		"Y": _tab(4)
		"Start": start_down = Time.get_ticks_msec()   # tap: menu, hold: test tools
		"Select": _tab(5)
		"L1": main._set_zoom(main.zoom * 1.25)
		"R1": main._set_zoom(main.zoom * 0.8)
		"L2": _tab(3)
		"R2": _tab(1)
