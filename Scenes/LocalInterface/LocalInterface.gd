extends Node

'''
Connects the local player's harness to their actual physical inputs.
Responsible for handling physical inputs and physical outputs.
'''

#TODO: transfer playerharness input logic here, get local harness reference

const clear_color : Color = Color(Color.BLACK, 0.0)

const INPUT_MAP := {
	"move_left":  PlayerHarness.Action.left,
	"move_right": PlayerHarness.Action.right,
	"move_up":    PlayerHarness.Action.up,
	"move_down":  PlayerHarness.Action.down,
	"Interact":   PlayerHarness.Action.interact,
	"smash":      PlayerHarness.Action.smash,
}

var curtain_tween : Tween

var local_harness : PlayerHarness

@onready var menu : MarginContainer = $Menu
@onready var camera : GameplayCamera = $Camera
@onready var curtains : ColorRect = $Curtains

signal faded_in 
signal faded_out


func _ready():
	fade_in(3)


func _input(event: InputEvent) -> void:
	if OneCut.at_title() and not OneCut.is_loading():
		if event.is_pressed() and not event.is_echo():
			OneCut.load_scene(OneCut.HOME_PATH)
			return
	elif event.is_action_pressed("Escape"):
		toggle_menu()
		return

	if not local_harness or not local_harness.is_multiplayer_authority():
		return

	if menu.visible:
		local_harness.held_mask = 0
		return

	# Ignore mouse motion / non-action events immediately
	if not event.is_action_type():
		return

	for action_name in INPUT_MAP:
		var flag: int = INPUT_MAP[action_name]
		if event.is_action_pressed(action_name, false, true):
			local_harness.held_mask |= flag
			local_harness.tap_mask ^= flag
			break
		elif event.is_action_released(action_name, true):
			local_harness.held_mask &= ~flag
			break
	

func fade_in(period : float = 0.75):
	if curtain_tween:
		curtain_tween.kill()
	curtain_tween = create_tween()
	curtain_tween.set_trans(Tween.TRANS_CIRC)
	curtain_tween.set_ease(Tween.EASE_IN)
	curtain_tween.tween_property(curtains, 'color', clear_color, period)
	curtain_tween.tween_callback(func ():
		curtains.visible = false 
		faded_in.emit()
		)

func fade_out(period : float = 1.5):
	curtains.visible = true
	if curtain_tween:
		curtain_tween.kill()
	curtain_tween = create_tween()
	curtain_tween.set_trans(Tween.TRANS_CIRC)
	curtain_tween.set_ease(Tween.EASE_IN)
	curtain_tween.tween_property(curtains, 'color', Color.BLACK, period)
	curtain_tween.tween_callback(func ():
		faded_out.emit()
		)
		

func toggle_menu(value = null):
	if value == null:
		menu.visible = not menu.visible
	else:
		assert(value is bool)
		menu.visible = value
		
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if menu.visible else Input.MOUSE_MODE_CAPTURED)
	return menu.visible


func _on_quit_pressed() -> void:
	OneCut.quit()


func _on_host_pressed() -> void:
	Matchmaking.start_private_game()


func _on_join_pressed() -> void:
	Matchmaking.join_private_game()		
