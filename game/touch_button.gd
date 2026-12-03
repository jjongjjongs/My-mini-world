class_name TouchButton
extends Button
## A button that also reacts to second-finger touches (while the other thumb
## holds the joystick), which normal buttons ignore.

signal touched


func _ready() -> void:
	pressed.connect(func(): if not _from_touch: touched.emit())


var _from_touch := false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_from_touch = true
		touched.emit()
		accept_event()
		get_tree().create_timer(0.3).timeout.connect(func(): _from_touch = false)
