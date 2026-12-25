extends Node

'''
Core module. Primary game session lifecycle lives here.
'''
 
#TODO: map/scene management based on matchmaking lifecycle signals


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

var active_scene : Node = null
var target_scene : Node = null

@onready var guy_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn")
@onready var home_prefab := preload("res://Scenes/Map/HOME.tscn")
@onready var duel_prefab :=  preload("res://Scenes/Map/Duel.tscn")


func _ready():
	active_scene = get_tree().current_scene
	target_scene = active_scene
	get_window().content_scale_size = GAMEPLAY_RESOLUTION
	#Matchmaking.created_session.connect(start_playing)
	#Matchmaking.joined_session.connect(start_playing)
	Matchmaking.session_initialized.connect(start_playing)
	Matchmaking.left_session.connect(go_home)


func spawn_player(player_id : int):
	var map = active_scene as Map
	var new_guy = guy_prefab.instantiate()
	new_guy.name = "Guy_%s" % player_id
	# TODO: this is where you would setup player cosmetics or something
	var player_harness : PlayerHarness = Matchmaking.player_harnesses[player_id]
	player_harness.guy = new_guy
	if player_harness == LocalInterface.local_harness:
		LocalInterface.camera.target_guy = new_guy
	map.add_child(new_guy)
	new_guy.global_position = map.get_spawn_point()
	print("spawned %s on %s" % [player_id, multiplayer.get_unique_id()])


func despawn_player(player_guy : Guy):
	if player_guy:
		player_guy.queue_free()


func start_playing() -> void:
	var new_duel_map = duel_prefab.instantiate() as Map
	switch_scene(new_duel_map, new_duel_map.build.bind(Matchmaking.session_seed))
	var load_result : Signal = await interrupt([loaded, load_failed])
	if load_result == loaded:
		#create guys for each harness in matchmaking
		#use current map to apply spawn strategy	
		for player_id in Matchmaking.player_harnesses.keys():
			spawn_player(player_id)
	if not Matchmaking.player_joined.is_connected(spawn_player):
		Matchmaking.player_joined.connect(spawn_player)
	if not Matchmaking.player_left.is_connected(despawn_player):
		Matchmaking.player_left.connect(despawn_player)


func go_home() -> void:
	if is_home():
		return
	var new_home = home_prefab.instantiate() as Map
	switch_scene(new_home, new_home.build.bind(randi()))
	if Matchmaking.player_joined.is_connected(spawn_player):
		Matchmaking.player_joined.disconnect(spawn_player)
	if Matchmaking.player_left.is_connected(despawn_player):
		Matchmaking.player_left.disconnect(despawn_player)


func quit() -> void:
	LocalInterface.fade_out()
	await LocalInterface.faded_out
	get_tree().quit()


func at_title() -> bool:
	if active_scene == null: return false
	return not active_scene is Map
	
func is_home() -> bool:
	if active_scene == null: return false
	return active_scene.scene_file_path == home_prefab.resource_path

func is_loading() -> bool:
	return active_scene != target_scene

func is_playing() -> bool:
	if active_scene == null: return false
	return not(at_title() or is_home() or is_loading())

	
func switch_scene(new_scene : Node, callback : Callable = Callable()) -> bool:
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

	#TODO: convert this into a callback system somehow
	if callback.is_valid(): # custom business logic for our map generation
		await callback.call()
		
	active_scene = target_scene
	loaded.emit()
	LocalInterface.fade_in()
	return true


static func unit_parabola(x:float, period:float):
		var scaled_x = (x-period) / period
		var y = -(pow(scaled_x, 2)) + 1
		return clampf(y, 0.0, 1.0)
	
	
func interrupt(signals : Array[Signal]) -> Signal:	
	if signals.is_empty():
		return Signal()
	
	# use refcounted as lightweight memory-safe container for our signal
	var _internal_gate := RefCounted.new() 
	# signals must be attached to an object, so we make one and add to that
	_internal_gate.add_user_signal("flag")
	# we need a ref to an ad-hoc signal for this specific array of interrupts
	var flag := Signal(_internal_gate, "flag")
	#var trigger := (func(winner: Signal) -> void: flag.emit(winner))
	
	# connect our internal _internal_gate to all signals
	var connections : Array[Array] = []
	for sig : Signal in signals:
		#creates closure over each signal, then strips the external signal args
		var closure := func(..._args) -> void: flag.emit(sig)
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
	
	
	
	
