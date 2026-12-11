class_name TouchStick
extends Control
## Drag anywhere on the left two-thirds of the screen to walk; push to the
## rim to run.

const RADIUS := 110.0
var value := Vector2.ZERO
var origin := Vector2.ZERO
var knob := Vector2.ZERO
var finger := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func release() -> void:
	finger = -1
	value = Vector2.ZERO
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and finger < 0 and event.position.x < get_viewport_rect().size.x * 0.66 and event.position.y > 80:
			finger = event.index
			origin = event.position
			knob = origin
		elif not event.pressed and event.index == finger:
			finger = -1
			value = Vector2.ZERO
		queue_redraw()
	elif event is InputEventScreenDrag and event.index == finger:
		var d: Vector2 = event.position - origin
		knob = origin + d.limit_length(RADIUS)
		value = d.limit_length(RADIUS) / RADIUS
		queue_redraw()

func _draw() -> void:
	if finger < 0: return
	draw_circle(origin, RADIUS, Color(1, 1, 1, 0.15))
	draw_arc(origin, RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.4), 3.0)
	draw_circle(knob, 42, Color(1, 1, 1, 0.45))
