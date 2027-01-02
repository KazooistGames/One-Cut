extends Node
'''
Manages player connectivity lifecycle and session data

The contract is that OK means you're in, any other error means you're back in a local session, and ERR_SKIP means a newer call took over. That isn't opinionated about your game. It just guarantees there's always a valid session.
'''
const DEBUG := true

signal player_joined(peer_id)
signal player_left(peer_id)

signal started()
signal joined()
signal left()
signal failed()

signal was_reset
signal _resetting
var _attempt := 0

## TODO: make this carry player and game information as needed
var session_data : Dictionary[String, String] = {}

## PlayerHarness assigned to each multiplayer peer_id
var all_players : Dictionary[int, PlayerHarness] = {}

@onready var harness_prefab := preload("res://Scenes/PlayerHarness/PlayerHarness.tscn")

## Spawns Playerplayers
@onready var spawner : MultiplayerSpawner = $MultiplayerSpawner

func _ready():
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	spawner.spawn_function = _spawn_harness
	
	
func start_local() -> Error:
	_reset()
	spawner.spawn({'peer_id' = 1})
	started.emit()
	return OK
	
		
func try_host() -> Error:
	_reset()
	var err: Error = network_enet.host_p2p()
	if err:
		start_local()
		return err
	spawner.spawn({'peer_id' = 1})
	started.emit()
	return OK
		

#TODO: launch UI interaction to acquire IP?
func try_join(ip := "127.0.0.1", timeout := 3.0) -> Error:
	_reset()
	var attempt := _attempt
	var err: Error = network_enet.join_p2p(ip)
	if not err:
		var deadline: Signal = get_tree().create_timer(timeout).timeout
		var gate := InterruptGate.new([
			joined, 
			multiplayer.connection_failed, 
			_resetting, 
			deadline])
		var result = await gate.wait()
		if attempt != _attempt:
			return ERR_SKIP
		if result != joined:
			err = ERR_CANT_CONNECT
	if err:
		start_local()
	return err
	


func start_public():
	_reset()
	var error : Error = await network_steam.host_p2p(session_data)
	if error == OK:
		spawner.spawn({'peer_id' = 1,'session_seed' = randi()})
		started.emit()


func find_public():
	'''
	Finds the best valid lobby to join or creates one
	'''
	_reset()
	for harness:PlayerHarness in all_players.values():
		harness.queue_free()
	all_players.clear()
	network_steam.list_lobbies()
	var lobbies = await Steam.lobby_match_list
	var candidate_lobby_ids = []
	for lobby_id in lobbies:
		#var all_players = Steam.getNumLobbyMembers(lobby_id)
		var lobby_status = Steam.getLobbyData(lobby_id, 'status')
		if lobby_status == 'open':
			candidate_lobby_ids.append(lobby_id)
	if not candidate_lobby_ids.is_empty():
		start_public()
	else:
		network_steam.join_p2p(candidate_lobby_ids.pick_random())		
	return

func leave() -> void:
	start_local()  # calls _reset(), not leave()
	left.emit()

func _reset() -> void:
	_attempt += 1
	_resetting.emit()
	network_enet.teardown_p2p()
	network_steam.teardown_p2p()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for harness: PlayerHarness in all_players.values():
		harness.get_parent().remove_child(harness)
		harness.queue_free()
	was_reset.emit()
	
func _fail(err: Error) -> Error:
	push_error("session failed: %s" % error_string(err))
	start_local()
	failed.emit()
	return err


func _spawn_harness(data) -> PlayerHarness:
	var peer_id: int = data.peer_id
	var harness: PlayerHarness = harness_prefab.instantiate()
	harness.name = "Player_%s" % peer_id
	harness.set_multiplayer_authority(peer_id)
	harness.ready.connect(_register.bind(peer_id, harness), CONNECT_ONE_SHOT)
	harness.tree_exiting.connect(_unregister.bind(peer_id))
	return harness

#func _free_harness(peer_id : int):
	#var harness := all_players[peer_id]
	#all_players.erase(peer_id)
	#if not is_instance_valid(harness):
		#return
	#player_left.emit(peer_id)

func _register(peer_id: int, harness: PlayerHarness) -> void:
	all_players[peer_id] = harness
	if peer_id == multiplayer.get_unique_id():
		if not multiplayer.is_server():
			joined.emit()
	player_joined.emit(peer_id)
	print("%s: registered player %s" % [multiplayer.get_unique_id(), peer_id])

func _unregister(peer_id: int) -> void:
	player_left.emit(peer_id)
	all_players.erase(peer_id)
	print("%s: unregistered player %s" % [multiplayer.get_unique_id(), peer_id])

func _on_connection_failed():
	_fail(0 as Error)
	return


func _on_connected_to_server():
	#TODO: introduce self to server
	return

func _on_server_disconnected():
	#TODO: perform takeover and re-initialize
	start_local()
	

func _on_peer_connected(peer_id):
	print("%s: gained connection from %s" % [peer_id, multiplayer.get_unique_id()])
	if multiplayer.is_server():
		spawner.spawn({'peer_id' = peer_id})


func _on_peer_disconnected(peer_id: int) -> void:
	print("%s: lost connection to %s" % [multiplayer.get_unique_id(), peer_id])
	if multiplayer.is_server() and all_players.has(peer_id):
		all_players[peer_id].queue_free()
	
	

	
