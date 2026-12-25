extends Node
'''
Maintains player hanresses and manages underlying method of connecting players.
'''

signal player_joined(player_id)
signal player_left(player_id)
signal created_session()
signal joined_session()
signal left_session()
signal session_initialized() 

var player_harnesses : Dictionary[int, PlayerHarness] = {}
var session_seed : int

@onready var harness_prefab := preload("res://Scenes/PlayerHarness/PlayerHarness.tscn")

func _ready():
	multiplayer.peer_connected.connect(_on_multiplayer_peer_connected)
	multiplayer.peer_disconnected.connect(_on_multiplayer_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_multiplayer_connected_to_server)
	multiplayer.server_disconnected.connect(_on_multiplayer_server_disconnected)


func _process(delta):
	for peer_id in player_harnesses.keys():
		var authority = player_harnesses[peer_id].get_multiplayer_authority()
		print("%s -> %s : %s" % [multiplayer.get_unique_id(), peer_id, authority])


func start_private_session():
	for peer_id in player_harnesses:
		remove_player(peer_id)
	player_harnesses.clear()
	var error := network_enet.host_p2p()
	if not error:
		initialize_session(randi())
		created_session.emit()


func join_private_session():
	for peer_id in player_harnesses:
		remove_player(peer_id)
	player_harnesses.clear()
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
	for peer_id in player_harnesses:
		remove_player(peer_id)
	player_harnesses.clear()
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
			initialize_session(randi())
			created_session.emit()
	else:
		network_steam.join_p2p(candidate_lobby_ids.pick_random())		
	return


func leave_session():
	for peer_id in player_harnesses:
		remove_player(peer_id)
	player_harnesses.clear()
	network_enet.teardown_p2p()
	network_steam.teardown_p2p()
	left_session.emit()



func initialize_player(peer_id : int):
	var new_harness : PlayerHarness = harness_prefab.instantiate()
	new_harness.name = "Harness_%s" % peer_id
	new_harness.set_multiplayer_authority(peer_id)
	add_child(new_harness)
	if peer_id == multiplayer.get_unique_id():
		LocalInterface.local_harness = new_harness
	player_harnesses[peer_id] = new_harness
	return new_harness


func remove_player(peer_id : int):
	#assert(peer_id != multiplayer.multiplayer_peer.get_unique_id())
	if peer_id == multiplayer.get_unique_id():
		LocalInterface.local_harness = null
	player_harnesses[peer_id].queue_free()
	player_harnesses.erase(peer_id)
	return


func _on_multiplayer_peer_connected(peer_id):
	print("%s connected to %s" % [peer_id, multiplayer.get_unique_id()])
	initialize_player(peer_id)
	player_joined.emit(peer_id)
	if multiplayer.is_server():
		initialize_session.rpc_id(peer_id, session_seed)


func _on_multiplayer_peer_disconnected(peer_id):
	print("%s disconnected from %s" % [peer_id, multiplayer.get_unique_id()])
	var player_guy : Guy = player_harnesses[peer_id].guy
	remove_player(peer_id)
	player_left.emit(player_guy)


func _on_multiplayer_connected_to_server():
	return
	#initialize_player(multiplayer.get_unique_id())


func _on_multiplayer_server_disconnected():
	leave_session()
	

#TODO: also assert host's record of session state.
@rpc('authority', 'reliable', 'call_remote')
func initialize_session(new_seed : int):
	initialize_player(multiplayer.get_unique_id())
	print("seed %s on %s" % [new_seed, multiplayer.get_unique_id()])
	session_seed = new_seed
	session_initialized.emit()
