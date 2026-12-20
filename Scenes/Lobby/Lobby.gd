extends Node


'''
manages player connectivity and provides gameplay harness lifecycle API.
Listens to global scene lifecycle and ensures GUY allocation is correct 
'''

const PORT : int = 9999
const MAX_CONNECTIONS : int = 2

var player_guys : Dictionary[int, Guy] = {}
var player_harnesses : Dictionary[int, GameplayHarness] = {}

enum Transport {
	enet,
	steam
}

var network_transport : Transport = Transport.enet

@onready var guy_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn")


func _ready():
	OneCut.loaded_map.connect(setup_for_map)
	OneCut.loading.connect(despawn_players)


func setup_for_map():
	if OneCut.is_playing() or OneCut.is_home():	
		add_player_to_match(1)	# add local player automatically		


func add_player_to_match(peer_id : int):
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


func remove_player_from_match(peer_id : int):
	assert(peer_id != multiplayer.multiplayer_peer.get_unique_id())
	player_guys[peer_id].queue_free()
	player_guys.erase(peer_id)
	player_harnesses.erase(peer_id)
	return

	
func despawn_players():
	PlayerInterface.camera.target_guy = null
	for guy in player_guys.values():
		guy.queue_free()
	player_guys.clear()
	player_harnesses.clear()
	
	
func try_create_match():
	match network_transport:
		Transport.enet:
			_host_enet()
		Transport.steam:
			return

			
			
func try_join_match():
	match network_transport:
		Transport.enet:
			#TODO: get the host ip from somewhere
			var host_ip = '127.0.0.1' # local testing with 2 sessions in one machine
			_join_enet(host_ip)
		Transport.steam:
			return
		
		
func try_leave_match():
	match network_transport:
		Transport.enet:
			_teardown_enet()
		Transport.steam:
			return
	despawn_players()
		
		
func _host_enet():
	var peer := ENetMultiplayerPeer.new()
	var error_code = peer.create_server(PORT, MAX_CONNECTIONS)
	if error_code: 
		return error_code
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(add_player_to_match)
	multiplayer.peer_disconnected.connect(remove_player_from_match)


func _join_enet(ip_address):
	var peer := ENetMultiplayerPeer.new()
	var error_code = peer.create_client(ip_address, PORT)
	if error_code: 
		return error_code
	multiplayer.multiplayer_peer = peer
	multiplayer.connection_failed.connect(try_leave_match)
	multiplayer.server_disconnected.connect(try_leave_match)

	
func _teardown_enet():
	if multiplayer.multiplayer_peer == null:
		return
		
	if multiplayer.is_server():
		multiplayer.peer_connected.disconnect(add_player_to_match)
		multiplayer.peer_disconnected.disconnect(remove_player_from_match)
	else:
		multiplayer.server_disconnected.disconnect(try_leave_match)
		multiplayer.connection_failed.disconnect(try_leave_match)
		
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null		
		
		
		
