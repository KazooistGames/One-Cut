extends Node


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	LocalInterface.camera.fixed_spot = Vector2i.ZERO
	LocalInterface.camera.fixed = false
	LocalInterface.toggle_menu(false)	


func _input(event: InputEvent) -> void:
	if OneCut.at_title() and not OneCut.is_loading():
		if event.is_pressed() and not event.is_echo():
			OneCut.go_home()
			return
