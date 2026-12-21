extends Node
'''
responsible for the multiplayer_peer lifecycle and connecting it to game business logic
'''

var player_guys : Dictionary[int, Guy] = {}
var player_harnesses : Dictionary[int, GameplayHarness] = {}

@onready var guy_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn")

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
