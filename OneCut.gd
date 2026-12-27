extends Node

'''
Core module. Primary game session lifecycle lives here.
'''
 
#TODO: map/scene management based on Session lifecycle signals

const GAMEPLAY_RESOLUTION := Vector2i(480, 270)
const MAX_PLAYERS := 2

signal loading()
signal loaded()
signal load_failed()

# collision layers:
enum LAYER{
	TERRAIN = 1,
	GUY = 1 << 1,
	OBSTACLES = 1 << 4
}

var active_game : Game = null
var new_game : Game = null

var active_scene : Node = null
var target_scene : Node = null

@onready var hub_prefab := preload("res://Scenes/Game/Hub/Hub.tscn")
@onready var duel_prefab :=  preload("res://Scenes/Game/Duel/Duel.tscn")


func _ready():
	active_scene = get_tree().current_scene
	target_scene = active_scene
	get_window().content_scale_size = GAMEPLAY_RESOLUTION


func go_home() -> void:
	if is_home():
		push_warning("Already home!")
		return
	Session.start_local()
	LocalInterface.fade_out()
	await LocalInterface.faded_out	
	loading.emit()
	var hub_size := Vector2i(12, 4)
	var hub_seed := randi()
	World.build_map(hub_size, hub_seed, [], false) 
	if at_title():
		get_tree().current_scene.queue_free()
		
	var true_map_size = hub_size * Cell.SIZE
	get_window().content_scale_size = true_map_size
	LocalInterface.camera.fixed_spot = true_map_size / 2
	LocalInterface.camera.fixed = true
	LocalInterface.toggle_menu(false)
	loaded.emit()
	LocalInterface.fade_in()
	
	#var load_result : Signal = await Kazooist.interrupt([loaded, load_failed])
	#if not load_result == loaded:
		##TODO: figure out how to deconstruct if we fail.
		#return
	

func quit() -> void:
	LocalInterface.fade_out()
	await LocalInterface.faded_out
	get_tree().quit()


func at_title() -> bool:
	if active_scene == null: return false
	return not active_scene is Game
	
func is_home() -> bool:
	if active_scene == null: return false
	return active_scene is Hub

func is_loading() -> bool:
	if active_scene == null: return true
	return active_scene != target_scene

func is_playing() -> bool:
	if active_scene == null: return false
	return active_scene is DuelWorld


func load_game(new_game : Game):
	await LocalInterface.faded_out	
	loading.emit()
	
func switch_scene(new_scene : Node, callback : Callable = Callable()) -> bool:
	#TODO: allow concurrent calls to coalesce
	assert(new_scene != null)
	assert(active_scene != null)
	
	target_scene = new_scene
	if active_scene.scene_file_path == target_scene.scene_file_path:
		push_warning('Reloading scene: ', target_scene.scene_file_path)

	LocalInterface.fade_out()
	await LocalInterface.faded_out	
	loading.emit()
	active_scene.queue_free()
	add_child(target_scene)
	await get_tree().process_frame
	#TODO: convert this into a callback system somehow
	if callback.is_valid(): # custom business logic for our map generation
		await callback.call()
		
	active_scene = target_scene
	loaded.emit()
	LocalInterface.fade_in()
	return true
