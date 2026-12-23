extends Node

'''
Core module. Primary game session lifecycle lives here.
'''
 
#TODO: map/scene management based on matchmaking lifecycle signals

const HOME_PATH := "res://Scenes/Map/HOME.tscn"
const DUEL_PATH :=  "res://Scenes/Map/Duel.tscn"

const GAMEPLAY_RESOLUTION := Vector2i(480, 270)

const MAX_PLAYERS := 2

signal loading()
signal loaded()

# collision layers:
enum LAYER{
	TERRAIN = 1,
	GUY = 1 << 1,
	OBSTACLES = 1 << 4
}

var active_scene : Node = null
var target_scene : Node = null


func _ready():
	active_scene = get_tree().current_scene
	target_scene = active_scene
	get_window().content_scale_size = GAMEPLAY_RESOLUTION
	Matchmaking.created_session.connect(start_playing)
	Matchmaking.joined_session.connect(start_playing)
	Matchmaking.left_session.connect(go_home)


func start_playing() -> void:
	load_scene(DUEL_PATH)
	
	await loaded

func go_home() -> void:
	if is_home():
		return
	await load_scene(HOME_PATH)
 	

func quit() -> void:
	LocalInterface.fade_out()
	await LocalInterface.faded_out
	get_tree().quit()

func at_title() -> bool:
	if active_scene == null: return false
	return not active_scene is Map
	
func is_home() -> bool:
	if active_scene == null: return false
	return active_scene.scene_file_path == HOME_PATH

func is_loading() -> bool:
	return active_scene != target_scene

func is_playing() -> bool:
	if active_scene == null: return false
	return not(at_title() or is_home() or is_loading())

	
func load_scene(scene_path : String) -> bool:
	assert(scene_path != '')
	assert(active_scene != null)

	if active_scene.scene_file_path == scene_path:
		push_warning('scene already loaded, reloading: ', scene_path)
	
	var scene_prefab := load(scene_path)
	if scene_prefab == null:
		return false
	target_scene = scene_prefab.instantiate()
	
	LocalInterface.fade_out()
	await LocalInterface.faded_out	
	loading.emit()
	active_scene.queue_free()

	add_child(target_scene)

	if target_scene is Map: # custom business logic for our map generation
		await target_scene.built
		
	active_scene = target_scene
	loaded.emit()
	LocalInterface.fade_in()
	return true


static func unit_parabola(x:float, period:float):
		var scaled_x = (x-period) / period
		var y = -(pow(scaled_x, 2)) + 1
		return clampf(y, 0.0, 1.0)
	
	
func await_any(interrupts : Array[Signal]) -> Signal:	
	if interrupts.is_empty():
		return Signal()
	
	# use refcounted as lightweight memory-safe container for our signal
	var _internal_gate := RefCounted.new() 
	# signals must be attached to an object, so we make one and add to that
	_internal_gate.add_user_signal("flag")
	# we need a ref to an ad-hoc signal for this specific array of interrupts
	var flag := Signal(_internal_gate, "flag")
	var trigger := (func(winner: Signal) -> void: flag.emit(winner))
	
	# connect our internal _internal_gate to all signals
	var connections : Array[Array] = []
	for sig : Signal in interrupts:
		#creates closure over each signal, then strips the external signal args
		var closure := trigger.bind(sig).unbind(10) 
		if not sig.is_connected(closure):
			sig.connect(closure)
			connections.append([sig, closure])
	
	# wait for one to pop
	var results = await flag
	
	# cleanup closures over the interrupt signals
	for pair: Array in connections:
		var sig = pair[0]
		var closure = pair[1]
		if sig.is_connected(closure):
			sig.disconnect(closure)
	
	#return the gate that triggered
	return results
	
	
	
	
