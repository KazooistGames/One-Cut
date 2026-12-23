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
	Matchmaking.created_game.connect(begin_game)
	Matchmaking.joined_game.connect(begin_game)
	Matchmaking.left_game.connect(go_home)


func begin_game() -> void:
	load_scene(DUEL_PATH)

func go_home() -> void:
	if not is_home():
		load_scene(HOME_PATH)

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

	
func load_scene(scene_path : String) -> void:
	assert(scene_path != '')
	assert(active_scene != null)

	if active_scene.scene_file_path == scene_path:
		push_warning('scene already loaded, reloading: ', scene_path)
	
	target_scene = load(scene_path).instantiate()
	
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



static func unit_parabola(x:float, period:float):
		var scaled_x = (x-period) / period
		var y = -(pow(scaled_x, 2)) + 1
		return clampf(y, 0.0, 1.0)
