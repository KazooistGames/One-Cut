extends Node

var armed := true

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	LocalInterface.camera.target_position = Vector2i.ZERO
	LocalInterface.toggle_menu(false)	
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	if OneCut.is_booting() and armed:
		if event.is_pressed() and not event.is_echo():
			armed = false
			OneCut.go_home()
			await LocalInterface.faded_out
			queue_free()
			return
