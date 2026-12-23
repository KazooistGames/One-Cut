extends Node
'''
responsible for the multiplayer_peer lifecycle and connecting it to game business logic
'''

#TODO: 	on peer connected, only create harness. 
#		Use spawner reference to create a callback
#		Guy becomes commodity, harness is the anchor that persists


signal player_joined(player_id)
signal player_left(player_id)

#TODO: move map creation out to a subscriber of these signals
signal created_game(game_data)
signal joined_game(game_data)
signal left_game(game_data)

var player_harnesses : Dictionary[int, PlayerHarness] = {}

@onready var guy_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn")
@onready var harness_prefab := preload("res://Scenes/PlayerHarness/PlayerHarness.tscn")

@onready var spawner : MultiplayerSpawner = $MultiplayerSpawner

func _ready():
	multiplayer.peer_connected.connect(_on_multiplayer_peer_connected)
	multiplayer.peer_disconnected.connect(_on_multiplayer_peer_disconnected)
	
	
func start_private_game():
	var error := network_enet.host_p2p()
	if not error:
		initialize_player(1)
	
	
func join_private_game():
	var host_ip = '127.0.0.1'
	#TODO: launch UI interaction to get IP address
	network_enet.join(host_ip)
	
	
func find_public_game():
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
	else:
		network_steam.join_p2p(candidate_lobby_ids.pick_random())		
	return


func leave_game():
	network_enet.teardown_p2p()
	network_steam.teardown_p2p()


func initialize_player(peer_id : int):

	var new_harness : PlayerHarness = harness_prefab.instantiate()
	new_harness.set_multiplayer_authority(peer_id)
	player_harnesses[peer_id] = new_harness
	add_child(new_harness)
	return new_harness
	
	
func remove_player(peer_id : int):
	assert(peer_id != multiplayer.multiplayer_peer.get_unique_id())
	player_harnesses[peer_id].queue_free()
	player_harnesses.erase(peer_id)
	return

	
func remove_all_players():
	LocalInterface.camera.target_guy = null
	for peer in player_harnesses.keys():
		remove_player(peer)
	player_harnesses.clear()


func _on_multiplayer_peer_connected(peer_id):
	initialize_player(peer_id)
	player_joined.emit(peer_id)
	
func _on_multiplayer_peer_disconnected(peer_id):
	remove_player(peer_id)
	player_left.emit(peer_id)
