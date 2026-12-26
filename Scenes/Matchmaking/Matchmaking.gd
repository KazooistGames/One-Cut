extends Node
'''
Maintains player hanresses and manages underlying method of connecting players.
'''

signal player_joined(peer_id)
signal player_left(peer_id)
#signal created_session()
signal joined_session()
signal left_session()
signal session_initialized() 

## PlayerHarness assigned to each multiplayer peer_id
var harnesses : Dictionary[int, PlayerHarness] = {}
var session_seed : int

@onready var harness_prefab := preload("res://Scenes/PlayerHarness/PlayerHarness.tscn")

@onready var harness_spawner : MultiplayerSpawner = $MultiplayerSpawner

func _ready():
	multiplayer.peer_connected.connect(_on_multiplayer_peer_connected)
	multiplayer.peer_disconnected.connect(_on_multiplayer_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_multiplayer_connected_to_server)
	multiplayer.server_disconnected.connect(_on_multiplayer_server_disconnected)
	harness_spawner.spawn_function = add_player
	harness_spawner.despawned.connect(remove_player)
	
	
func start_private_session():
	for harness:PlayerHarness in harnesses.values():
		harness.queue_free()
	harnesses.clear()
	var error := network_enet.host_p2p()
	if not error:
		add_child(add_player({'session_seed': randi(), 'peer_id': 1}), true)
		joined_session.emit()
	else:
		leave_session()


func join_private_session():
	for harness:PlayerHarness in harnesses.values():
		harness.queue_free()
	harnesses.clear()
	var host_ip = '127.0.0.1'
	#TODO: launch UI interaction to get IP address
	var error := network_enet.join_p2p(host_ip)
	#TODO : what do we do if client fails to join?
	if error == OK:
		joined_session.emit()


func find_public_session():
	'''
	Finds the best valid lobby to join or creates one
	'''
	for harness:PlayerHarness in harnesses.values():
		harness.queue_free()
	harnesses.clear()
	network_steam.list_lobbies()
	var lobbies = await Steam.lobby_match_list
	var candidate_lobby_ids = []
	for lobby_id in lobbies:
		#var players = Steam.getNumLobbyMembers(lobby_id)
		var lobby_status = Steam.getLobbyData(lobby_id, 'status')
		if lobby_status == 'open':
			candidate_lobby_ids.append(lobby_id)
	var game_data : Dictionary[String, String] = {}
	if candidate_lobby_ids.is_empty():
		var error := await network_steam.host_p2p(game_data)
		if error == OK:
			add_child(add_player({'session_seed': randi(), 'peer_id': 1}))
			joined_session.emit()
	else:
		network_steam.join_p2p(candidate_lobby_ids.pick_random())		
	return


func leave_session():
	# MultiplayerSpawner should handle despawn automatically on disconnect
	LocalInterface.harness = null
	network_enet.teardown_p2p()
	network_steam.teardown_p2p()
	for harness:PlayerHarness in harnesses.values():
		harness.queue_free()
	harnesses.clear()
	left_session.emit()


func _on_multiplayer_peer_connected(peer_id):
	print("%s: gained connection from %s" % [peer_id, multiplayer.get_unique_id()])
	if multiplayer.is_server():
		harness_spawner.spawn({'peer_id' = peer_id,'session_seed' = session_seed})

func _on_multiplayer_peer_disconnected(peer_id):
	print("%s: lost connection to %s" % [multiplayer.get_unique_id(), peer_id])
	if multiplayer.is_server():
		harnesses[peer_id].queue_free()
		player_left.emit()
		
func _on_multiplayer_connected_to_server():
	#TODO: introduce self to server
	return

func _on_multiplayer_server_disconnected():
	leave_session()
	

func add_player(data):
	#asserts the servers record of the current session state
	var new_seed = data['session_seed']
	print("seed %s on %s" % [new_seed, multiplayer.get_unique_id()])
	session_seed = new_seed
	session_initialized.emit()
	#builds player harness
	var new_harness : PlayerHarness = harness_prefab.instantiate()
	var peer_id = data['peer_id']
	new_harness.name = "Harness_%s" % peer_id
	new_harness.set_multiplayer_authority(peer_id)
	if peer_id == multiplayer.get_unique_id():
		LocalInterface.harness = new_harness
	harnesses[peer_id] = new_harness
	player_joined.emit(peer_id)
	return new_harness


func remove_player(peer_id : int):
	var harness := harnesses[peer_id]
	harnesses.erase(peer_id)
	if not is_instance_valid(harness):
		return
	elif harness == LocalInterface.harness:
		LocalInterface.harness = null
	player_left.emit(peer_id)
