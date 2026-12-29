extends Node

'''
Core module. Primary game session lifecycle lives here.
'''
 
#TODO: map/scene management based on Session lifecycle signals

const MAX_PLAYERS := 2
const HUB_CHUNK_SIZE := Vector2i(12, 4)
const HUB_IDLE_TIMEOUT := 15.0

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

var active_game : Game = null
var new_game : Game = null

var active_scene : Node = null
var target_scene : Node = null


@onready var hub_prefab := preload("res://Scenes/Game/Hub/Hub.tscn")
@onready var duel_prefab :=  preload("res://Scenes/Game/Duel/Duel.tscn")


func _ready():
	active_scene = get_tree().current_scene
	target_scene = active_scene


func _process(_delta: float) -> void:
	if is_home():
		LocalInterface.camera.fixed_spot = World.map.raw_chunk_size / 2
		if LocalInterface.idle_timer >= HUB_IDLE_TIMEOUT:
			LocalInterface.camera.fixed_spot.y -= World.map.raw_chunk_size.y


func go_home() -> void:
	if is_home():
		push_warning("Already home!")
		return
	elif is_loading():
		push_warning("Already loading something!")
		return

	LocalInterface.fade_out()
	await LocalInterface.faded_out	
	_state = GameState.loading
	loading.emit()
	
	Session.start_local()
	World.build_map(HUB_CHUNK_SIZE, randi(), [], {Vector2i.UP:Cell.Sky_Templates[0]}) 
	for peer_id in Session.players:	
		var harness : PlayerHarness = Session.players[peer_id]
		var spawn : Vector2i = World.map.bounding_rect.get_center() - Vector2i(0, 500)
		print(spawn)
		harness.path_to_guy = World.create_guy(peer_id, spawn).get_path()
	get_window().content_scale_size =  World.map.raw_chunk_size
	LocalInterface.camera.global_position = World.map.raw_chunk_size / 2
	LocalInterface.camera.fixed = true
	LocalInterface.toggle_menu(false)
	LocalInterface.idle_timer = HUB_IDLE_TIMEOUT
	_state = GameState.home
	loaded.emit()
	LocalInterface.fade_in()
	await LocalInterface.faded_in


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
