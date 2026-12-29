extends Node

'''
Connects the local player's harness to their actual physical inputs.
Responsible for handling physical inputs and physical outputs.
'''

#TODO: use harness to hookup camera to guy

const clear_color : Color = Color(Color.BLACK, 0.0)

signal faded_in 
signal faded_out

var curtain_tween : Tween
var harness : PlayerHarness

var idle_timer := 0.0

var my_guy : Guy :
	get():
		if is_instance_valid(harness):
			return get_node_or_null(harness.path_to_guy)
		else:
			return null

@onready var menu : MarginContainer = $Menu
@onready var camera : GameplayCamera = $Camera
@onready var curtains : ColorRect = $Curtains
@onready var hud = $HUD
@onready var poise_meter : ColorRect = $HUD/poise_meter
@onready var fov_light : PointLight2D = $PointLight2D

func _ready():
	fade_in(1.5)


func _process(delta: float) -> void:
	if OneCut.is_loading():
		toggle_menu(false)
	else:
		idle_timer += delta
		
	if my_guy:
		poise_meter.size.x = my_guy.Poise * 100
	else:
		hud.visible = false
		
	if harness and menu.visible :
		harness.held_mask = 0
		return
			

func _input(event: InputEvent) -> void:
	if OneCut.is_loading() or OneCut.is_booting():
		return	
	elif event.is_action_pressed("escape"):
		toggle_menu()
		return
	elif harness == null:
		return
	elif not event.is_action_type():
		return	
		
	idle_timer = 0
	# Ignore mouse motion / non-action events immediately

	for action_name in PlayerHarness.Action.keys():
		var flag: int = PlayerHarness.Action[action_name]
		if event.is_action_pressed(action_name, false, true):
			harness.held_mask |= flag
			break
		elif event.is_action_released(action_name, true):
			harness.held_mask &= ~flag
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
		
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if menu.visible else Input.MOUSE_MODE_CONFINED)
	return menu.visible


func _on_quit_pressed() -> void:
	toggle_menu(false)
	if OneCut.is_dueling():
		OneCut.go_home()
	else: 
		OneCut.quit()

func _on_duel_pressed() -> void:
	if OneCut.is_loading():
		return
	elif not OneCut.is_dueling():
		OneCut.duel()

	
