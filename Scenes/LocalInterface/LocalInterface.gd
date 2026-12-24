extends Node

'''
Connects the local player's harness to their actual physical inputs.
Responsible for handling physical inputs and physical outputs.
'''

#TODO: use local_harness to hookup camera to guy

const clear_color : Color = Color(Color.BLACK, 0.0)

signal faded_in 
signal faded_out


var curtain_tween : Tween
var local_harness : PlayerHarness

@onready var menu : MarginContainer = $Menu
@onready var camera : GameplayCamera = $Camera
@onready var curtains : ColorRect = $Curtains

func _ready():
	fade_in(3)

func _process(delta: float) -> void:
	if local_harness:
		camera.target_guy = local_harness.guy

func _input(event: InputEvent) -> void:
	if OneCut.at_title() and not OneCut.is_loading():
		if event.is_pressed() and not event.is_echo():
			OneCut.go_home()
			return
	elif event.is_action_pressed("escape"):
		toggle_menu()
		return

	if local_harness:
		assert(local_harness.is_multiplayer_authority())	
		if menu.visible:
			local_harness.held_mask = 0
			return

		# Ignore mouse motion / non-action events immediately
		if not event.is_action_type():
			return

		for action_name in PlayerHarness.Action.keys():
			var flag: int = PlayerHarness.Action[action_name]
			if event.is_action_pressed(action_name, false, true):
				local_harness.held_mask |= flag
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
	toggle_menu(false)
	if OneCut.is_playing():
		Matchmaking.leave_session()
	else:
		OneCut.quit()


func _on_host_pressed() -> void:
	toggle_menu(false)
	Matchmaking.start_private_session()


func _on_join_pressed() -> void:
	toggle_menu(false)
	Matchmaking.join_private_session()		
	
	
