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

@onready var hub_prefab := preload("res://Scenes/Game/Hub/Hub.tscn")
@onready var duel_prefab :=  preload("res://Scenes/Game/Duel/Duel.tscn")


func _ready():
	active_scene = get_tree().current_scene
	target_scene = active_scene
	get_window().content_scale_size = GAMEPLAY_RESOLUTION
	Matchmaking.session_initialized.connect(enter_duel)
	Matchmaking.left_session.connect(go_home)
	
	
func enter_duel() -> void:
	var new_duel = duel_prefab.instantiate() as Game
	switch_scene(new_duel, new_duel.play.bind(Matchmaking.session_seed))
	
	var load_result : Signal = await interrupt([loaded, load_failed])
	if not load_result == loaded:
		#TODO: figure out how to deconstruct if we fail.
		return
	
	for id in Matchmaking.peers.keys():
		add_player_to_game(id)
	
	if multiplayer.is_server():
		if not Matchmaking.player_joined.is_connected(add_player_to_game):
			Matchmaking.player_joined.connect(add_player_to_game)
		if not Matchmaking.player_left.is_connected(remove_player_from_game):
			Matchmaking.player_left.connect(remove_player_from_game)


func go_home() -> void:
	if is_home():
		push_warning("Already home!")
		return
	var new_home = hub_prefab.instantiate() as Game
	switch_scene(new_home, new_home.play.bind(randi()))
	
	var load_result : Signal = await interrupt([loaded, load_failed])
	if not load_result == loaded:
		#TODO: figure out how to deconstruct if we fail.
		return
	
	#Matchmaking.add_harness({"peer_id": 1, "session_seed": randi()})
	#add_player_to_game(1)
	
	if Matchmaking.player_joined.is_connected(add_player_to_game):
		Matchmaking.player_joined.disconnect(add_player_to_game)
	if Matchmaking.player_left.is_connected(remove_player_from_game):
		Matchmaking.player_left.disconnect(remove_player_from_game)


func quit() -> void:
	LocalInterface.fade_out()
	await LocalInterface.faded_out
	get_tree().quit()


func add_player_to_game(player_id : int):
	var game = active_scene as Game
	# TODO: this is where you would setup player cosmetics or something
	var harness : PlayerHarness = Matchmaking.peers[player_id]
	var guy : Guy = game.spawner.spawn({'id': player_id})
	harness.path_to_guy = guy.get_path()
	if harness == LocalInterface.harness:
		LocalInterface.camera.target_guy = guy
	

func remove_player_from_game(player_id : int):
	if is_multiplayer_authority():
		var game = active_scene as Game
		game.despawn_character(player_id)
	print("%s: despawned %s" % [multiplayer.get_unique_id(), player_id])


func at_title() -> bool:
	if active_scene == null: return false
	return not active_scene is Game
	
func is_home() -> bool:
	if active_scene == null: return false
	return active_scene.scene_file_path == hub_prefab.resource_path

func is_loading() -> bool:
	return active_scene != target_scene

func is_playing() -> bool:
	if active_scene == null: return false
	return not(at_title() or is_home() or is_loading())

	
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
	
	
	
	
