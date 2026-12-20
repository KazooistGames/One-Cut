extends Node

const PORT : int = 9999
const MAX_CONNECTIONS : int = 2

'''
manages player connectivity and provides gameplay harness lifecycle API
'''

var player_guys : Array[Guy] = []
var player_harnesses : Array[GameplayHarness] = []

enum Transport {
	enet,
	steam
}
var network_transport : Transport = Transport.enet

@onready var guy_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn")


func add_player_to_match():
	#TODO: take a peer_id and set the name + owner for netcode
	var new_guy := spawn_player()

func remove_player_from_match():
	#TODO: remove harness and tear down peer connection
	return

func spawn_player(position : Vector2i = Vector2i(250, -50)) -> Guy:
	var new_guy : Guy = guy_prefab.instantiate()
	player_guys.append(new_guy)
	add_child(new_guy)
	
	var new_harness : GameplayHarness = GameplayHarness.new()
	player_harnesses.append(new_harness)
	new_guy.add_child(new_harness)
	
	PlayerInterface.camera.target_guy = new_guy
	new_guy.position = position

	return new_guy
	
	
func despawn_players():
	for guy in player_guys:
		guy.queue_free()
	player_guys.clear()
	PlayerInterface.camera.target_guy = null
	
	
func try_create_game():
	match network_transport:
		Transport.enet:
			_host_enet()
		Transport.steam:
			return
			
			
func try_join_game():
	match network_transport:
		Transport.enet:
			#TODO: get the host ip from somewhere
			var host_ip
			_join_enet(host_ip)
		Transport.steam:
			return
			
		
func _host_enet():
	var peer := ENetMultiplayerPeer.new()
	var error_code = peer.create_server(PORT, MAX_CONNECTIONS)
	if error_code: 
		return error_code
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(add_player_to_match)


func _join_enet(ip_address):
	var peer := ENetMultiplayerPeer.new()
	var error_code = peer.create_client(ip_address, PORT)
	if error_code: 
		return error_code
	multiplayer.multiplayer_peer = peer
