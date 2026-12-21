extends Node


const TITLE_PATH = "res://TITLE.tscn"
const HOME_PATH = "res://Scenes/Map/HOME.tscn"
const GAMEPLAY_RESOLUTION := Vector2i(480, 270)


signal loading()
signal loaded()

# collision layers:
enum LAYER{
	TERRAIN = 1,
	GUY = 1 << 1,
	OBSTACLES = 1 << 4
}

var active_scene : Node
var target_scene : Node
var true_map_size : Vector2i


func _ready():
	active_scene = get_tree().current_scene
	target_scene = active_scene
	get_window().content_scale_size = GAMEPLAY_RESOLUTION

func start_private_game():
	enet_network.host()
	load_scene("res://Scenes/Map/Duel.tscn")
	
func join_private_game():
	var host_ip = '127.0.0.1'
	enet_network.join(host_ip)
	
	
func find_public_game():
	
	
	
func load_scene(scene_path : String) -> void:
	assert(scene_path != '')
	assert(active_scene != null)

	if active_scene.scene_file_path == scene_path:
		push_warning('scene already loaded, reloading: ', scene_path)
	
	target_scene = load(scene_path).instantiate()
	
	PlayerInterface.fade_out()
	await PlayerInterface.faded_out	
	loading.emit()
	active_scene.queue_free()

	add_child(target_scene)

	if target_scene is Map: # custom business logic for our map generation
		await target_scene.built
		
	active_scene = target_scene
	loaded.emit()
	PlayerInterface.fade_in()


func quit() -> void:
	if is_loading():
		return
	elif active_scene == null:
		get_tree().quit()
	elif is_home():
		load_scene(TITLE_PATH)
	else:
		load_scene(HOME_PATH)


func at_title() -> bool:
	if active_scene == null: return false
	return active_scene.scene_file_path == TITLE_PATH
	
func is_home() -> bool:
	if active_scene == null: return false
	return false if active_scene == null else active_scene.scene_file_path == HOME_PATH

func is_loading() -> bool:
	return active_scene != target_scene

func is_playing() -> bool:
	if active_scene == null: return false
	return not(at_title() or is_home() or is_loading())


static func unit_parabola(x:float, period:float):
		var scaled_x = (x-period) / period
		var y = -(pow(scaled_x, 2)) + 1
		return clampf(y, 0.0, 1.0)
