extends Node
'''
Maintains player hanresses and manages underlying method of connecting players.
'''

signal player_joined(player_id)
signal player_left(player_id)
signal created_session()
signal joined_session()
signal left_session()

#TODO: use this as the signal that we are sync'd with the host's seed
signal session_initialized() 

var player_harnesses : Dictionary[int, PlayerHarness] = {}

var session_seed : int

@onready var harness_prefab := preload("res://Scenes/PlayerHarness/PlayerHarness.tscn")


func _ready():
	multiplayer.peer_connected.connect(_on_multiplayer_peer_connected)
	multiplayer.peer_disconnected.connect(_on_multiplayer_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_multiplayer_connected_to_server)
	multiplayer.server_disconnected.connect(_on_multiplayer_server_disconnected)

func start_private_session():
	var error := network_enet.host_p2p()
	if not error:
		initialize_session(randi())
		initialize_player(1)
		created_session.emit()


func join_private_session():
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
			initialize_player(1)
			initialize_session(randi())
			created_session.emit()
	else:
		network_steam.join_p2p(candidate_lobby_ids.pick_random())		
	return


func leave_session():
	LocalInterface.local_harness.set_multiplayer_authority(1)
	network_enet.teardown_p2p()
	network_steam.teardown_p2p()
	left_session.emit()


func initialize_player(peer_id : int):
	var new_harness : PlayerHarness = harness_prefab.instantiate()
	new_harness.name = str(peer_id)
	new_harness.set_multiplayer_authority(peer_id)
	add_child(new_harness)
	if peer_id == multiplayer.get_unique_id():
		LocalInterface.local_harness = new_harness
	player_harnesses[peer_id] = new_harness
	return new_harness


func remove_player(peer_id : int):
	assert(peer_id != multiplayer.multiplayer_peer.get_unique_id())
	if peer_id == multiplayer.get_unique_id():
		LocalInterface.local_harness = null
	player_harnesses[peer_id].queue_free()
	player_harnesses.erase(peer_id)
	return


func remove_all_players():
	LocalInterface.camera.target_guy = null
	for peer in player_harnesses.keys():
		remove_player(peer)
	player_harnesses.clear()



func _on_multiplayer_peer_connected(peer_id):
	print("%s connected to %s" % [peer_id, multiplayer.get_unique_id()])
	initialize_player(peer_id)
	player_joined.emit(peer_id)
	if multiplayer.is_server():
		initialize_session.rpc_id(peer_id, session_seed)


func _on_multiplayer_peer_disconnected(peer_id):
	print("%s disconnected from %s" % [peer_id, multiplayer.get_unique_id()])
	remove_player(peer_id)
	player_left.emit(peer_id)


func _on_multiplayer_connected_to_server():
	initialize_player(multiplayer.get_unique_id())

func _on_multiplayer_server_disconnected():
	leave_session()
	

@rpc('authority', 'reliable', 'call_remote')
func initialize_session(new_seed : int):
	print("seed %s on %s" % [new_seed, multiplayer.get_unique_id()])
	session_seed = new_seed
	session_initialized.emit()
