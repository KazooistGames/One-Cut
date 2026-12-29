extends Node
'''
Manages player connectivity lifecycle and session data
'''

signal player_joined(peer_id)
signal player_left(peer_id)

signal started_new()
signal joined_existing()
signal left()
signal failed()


## TODO: make this carry player and game information as needed
var session_data : Dictionary[String, String] = {}

## PlayerHarness assigned to each multiplayer peer_id
var players : Dictionary[int, PlayerHarness] = {}

@onready var harness_prefab := preload("res://Scenes/PlayerHarness/PlayerHarness.tscn")

## Spawns Playerplayers
@onready var spawner : MultiplayerSpawner = $MultiplayerSpawner

func _ready():
	
	multiplayer.peer_connected.connect(_on_multiplayer_peer_connected)
	multiplayer.peer_disconnected.connect(_on_multiplayer_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_multiplayer_connected_to_server)
	multiplayer.server_disconnected.connect(_on_multiplayer_server_disconnected)
	multiplayer.connection_failed
	spawner.spawn_function = _spawn_harness
	spawner.despawned.connect(_free_harness)
	
	
func start_local():
	leave()
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()	
	spawner.spawn({'peer_id' = 1,'session_seed' = randi()})
	started_new.emit()
	
		
func start_private() -> bool:
	leave()
	for harness:PlayerHarness in players.values():
		harness.queue_free()
	players.clear()
	var error : Error = network_enet.host_p2p()
	if not error:
		spawner.spawn({'peer_id' = 1,'session_seed' = randi()})
		started_new.emit()
		return true
	else:
		failed.emit()
		start_local()
		return false
		

#TODO: launch UI interaction to get IP address and provide injection
func join_private() -> bool:
	for harness:PlayerHarness in players.values():
		harness.queue_free()
	players.clear()
	var host_ip = '127.0.0.1'
	var error : Error = network_enet.join_p2p(host_ip)
	if error:
		failed.emit()
		return false
	var result = await Kazooist.interrupt([
		multiplayer.connection_failed,
		multiplayer.connected_to_server])
	#TODO : what do we do if client fails to join?
	if result == multiplayer.connection_failed:
		push_error("failed to join private_session")
		failed.emit()
		return false
	else:
		joined_existing.emit()
		return true
	


func start_public():
	var error : Error = await network_steam.host_p2p(session_data)
	if error == OK:
		spawner.spawn({'peer_id' = 1,'session_seed' = randi()})
		started_new.emit()


func find_public():
	'''
	Finds the best valid lobby to join or creates one
	'''
	for harness:PlayerHarness in players.values():
		harness.queue_free()
	players.clear()
	network_steam.list_lobbies()
	var lobbies = await Steam.lobby_match_list
	var candidate_lobby_ids = []
	for lobby_id in lobbies:
		#var players = Steam.getNumLobbyMembers(lobby_id)
		var lobby_status = Steam.getLobbyData(lobby_id, 'status')
		if lobby_status == 'open':
			candidate_lobby_ids.append(lobby_id)
	if not candidate_lobby_ids.is_empty():
		start_public()
	else:
		network_steam.join_p2p(candidate_lobby_ids.pick_random())		
	return


func leave():
	# MultiplayerSpawner should handle despawn automatically on disconnect
	LocalInterface.harness = null
	network_enet.teardown_p2p()
	network_steam.teardown_p2p()
	for harness:PlayerHarness in players.values():
		harness.queue_free()
	players.clear()
	left.emit()


func _spawn_harness(data) -> PlayerHarness:
	var new_harness : PlayerHarness = harness_prefab.instantiate()
	var peer_id = data['peer_id']
	print("%s: spawning harness %s" % [multiplayer.get_unique_id(), peer_id])
	new_harness.name = "Harness_%s" % peer_id
	new_harness.set_multiplayer_authority(peer_id)
	if peer_id == multiplayer.get_unique_id():
		LocalInterface.harness = new_harness
	players[peer_id] = new_harness
	player_joined.emit(peer_id)
	return new_harness


func _free_harness(peer_id : int):
	print("%s: freeing harness %s" % [multiplayer.get_unique_id(), peer_id])
	var harness := players[peer_id]
	players.erase(peer_id)
	if not is_instance_valid(harness):
		return
	elif harness == LocalInterface.harness:
		LocalInterface.harness = null
	player_left.emit(peer_id)


func _on_multiplayer_connection_failed():
	return


func _on_multiplayer_peer_connected(peer_id):
	print("%s: gained connection from %s" % [peer_id, multiplayer.get_unique_id()])
	if multiplayer.is_server():
		spawner.spawn({'peer_id' = peer_id})


func _on_multiplayer_peer_disconnected(peer_id):
	print("%s: lost connection to %s" % [multiplayer.get_unique_id(), peer_id])
	if multiplayer.is_server():
		players[peer_id].queue_free()
		player_left.emit(peer_id)
		
func _on_multiplayer_connected_to_server():
	#TODO: introduce self to server
	return

func _on_multiplayer_server_disconnected():
	start_local()
	
