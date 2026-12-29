extends Node

'''
Core module. Primary game session lifecycle lives here.
'''
 
#TODO: map/scene management based on Session lifecycle signals

const MAX_PLAYERS := 2
const DUEL_IDLE_TIMEOUT := 60.0

signal loading()
signal loaded()


# collision layers:
enum LAYER{
	BOUNDARY = 1,
	TERRAIN = 1 << 1,
	OBSTACLES = 1 << 2,
	GUY = 1 << 5,
}

enum GameState{
	booting,
	loading,
	home,
	dueling,
}
var _state : GameState = GameState.booting 


var active_scene : Node = null
var target_scene : Node = null


func _ready():
	active_scene = get_tree().current_scene
	target_scene = active_scene


func _process(delta: float) -> void:
	
	if not LocalInterface.harness:
		pass
		
	elif not LocalInterface.my_guy:
		pass
		
	else:
		var my_guy = LocalInterface.my_guy
		var bushes : Array[Node] = get_tree().get_nodes_in_group("Bush")
		for bush in bushes:
			bush.Transparent = bush.inhabitants.has()
		var guys : Array[Node] = get_tree().get_nodes_in_group("Guy")
		for other_guy in guys:
			if other_guy == my_guy:
				pass
			else:
				other_guy.sprite.visible = true
				for concealment in other_guy.Concealments:
					if concealment == null:
						continue
					elif not my_guy.Concealments.has(concealment):
						other_guy.sprite.visible = false
			
func duel() -> void:
	if is_dueling():
		push_warning("Already dueling!")
		return
	elif is_loading():
		push_warning("Already loading something!")
		return
		
	load_instance(Instance_Duel.new())


func go_home() -> void:
	if is_home():
		push_warning("Already home!")
		return
	elif is_loading():
		push_warning("Already loading something!")
		return
	
	load_instance(Instance_Hub.new())
	


func quit() -> void:
	LocalInterface.fade_out()
	await LocalInterface.faded_out
	get_tree().quit()

func is_booting() -> bool:
	return _state == GameState.booting
	
func is_home() -> bool:
	return _state == GameState.home

func is_loading() -> bool:
	return _state == GameState.loading

func is_dueling() -> bool:
	return _state == GameState.dueling
	

func load_instance(new_instance : Instance):
	assert(is_instance_valid(new_instance))
	assert(not new_instance.is_inside_tree())
	
	LocalInterface.fade_out()
	await LocalInterface.faded_out	
	_state = GameState.loading
	loading.emit()
	
	add_child(new_instance)
	new_instance.setup()

	_state = GameState.home
	loaded.emit()
	LocalInterface.fade_in()
	await LocalInterface.faded_in
