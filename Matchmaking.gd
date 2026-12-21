extends Node
'''
responsible for the multiplayer_peer lifecycle and connecting it to game business logic
'''

var player_guys : Dictionary[int, Guy] = {}
var player_harnesses : Dictionary[int, GameplayHarness] = {}

@onready var guy_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn")


func start_private_game():
	network_enet.host()
	OneCut.load_scene("res://Scenes/Map/Duel.tscn")
	
func join_private_game():
	var host_ip = '127.0.0.1'
	network_enet.join(host_ip)
	
	
func find_public_game():
	'''
	Finds the best valid lobby to join or creates one
	'''
	network_steam.list_lobbies()
	var lobbies = await Steam.lobby_match_list
	var candidate_lobby_ids = []
	for lobby_id in lobbies:
		var players = Steam.getNumLobbyMembers(lobby_id)
		if players < OneCut.MAX_PLAYERS:
			candidate_lobby_ids.append(lobby_id)

	if candidate_lobby_ids.is_empty():
		network_steam.host_p2p()
	else:
		network_steam.join_p2p(candidate_lobby_ids.pick_random())
		
	return

func spawn_player(peer_id : int):
	var position : Vector2i = Vector2i(250, -50)
	var new_guy : Guy = guy_prefab.instantiate()
	new_guy.name = str(peer_id)
	add_child(new_guy)
	
	#TODO handoff ownership	
	var new_harness : GameplayHarness = GameplayHarness.new()
	new_guy.add_child(new_harness)
	new_guy.position = position
	
	player_harnesses[peer_id] = new_harness
	player_guys[peer_id] = new_guy

	if peer_id == multiplayer.multiplayer_peer.get_unique_id():
		PlayerInterface.camera.target_guy = new_guy
	
	return new_guy
	
func remove_player(peer_id : int):
	assert(peer_id != multiplayer.multiplayer_peer.get_unique_id())
	player_guys[peer_id].queue_free()
	player_guys.erase(peer_id)
	player_harnesses.erase(peer_id)
	return

	
func remove_all_players():
	PlayerInterface.camera.target_guy = null
	for peer in player_guys.keys():
		remove_player(peer)
	player_guys.clear()
	player_harnesses.clear()
