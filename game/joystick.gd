class_name Joystick
extends Control
## Touch stick for the left thumb. `vector` is the stick position, length 0..1
## (x right, y down).

var vector := Vector2.ZERO
var touch := -1
var center := Vector2.ZERO
const RADIUS := 70.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and touch == -1:
			touch = event.index
			center = event.position
			update_stick(event.position)
			accept_event()
		elif not event.pressed and event.index == touch:
			release()
			accept_event()
	elif event is InputEventScreenDrag and event.index == touch:
		update_stick(event.position)
		accept_event()


func release() -> void:
	touch = -1
	vector = Vector2.ZERO
	queue_redraw()


func update_stick(p: Vector2) -> void:
	var d := p - center
	if d.length() > RADIUS:
		center += d - d.normalized() * RADIUS
		d = d.normalized() * RADIUS
	vector = d / RADIUS
	queue_redraw()


func _draw() -> void:
	var c := center if touch != -1 else Vector2(size.x * 0.4, size.y * 0.62)
	draw_circle(c, RADIUS + 10.0, Color(1, 1, 1, 0.18))
	draw_arc(c, RADIUS + 10.0, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0)
	draw_circle(c + vector * RADIUS, 34.0, Color(1, 1, 1, 0.75))
