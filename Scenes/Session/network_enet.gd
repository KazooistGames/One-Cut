extends Node


'''
provides ergonomic ethernet networking API and a little bit of lifecycle management
'''

const TIMEOUT : int = 30
const PORT : int = 9999


func _ready() -> void:
	multiplayer.connection_failed.connect(teardown_p2p)
	multiplayer.server_disconnected.connect(teardown_p2p)
 

func host_p2p() -> Error:
	teardown_p2p()
	var peer := ENetMultiplayerPeer.new()
	var error_code := peer.create_server(PORT, OneCut.MAX_PLAYERS)
	if error_code: 
		push_warning("Failed to create enet HOST (%s)" % error_code)
		return error_code
	multiplayer.multiplayer_peer = peer
	return OK


#TODO: make this open peer connections to ALL clients 
func join_p2p(ip_address) -> Error:
	teardown_p2p()
	var peer := ENetMultiplayerPeer.new()
	var error_code = peer.create_client(ip_address, PORT)
	if error_code: 
		push_warning("Failed to create enet CLIENT (%s)" % error_code)
		return error_code

	multiplayer.multiplayer_peer = peer
	return OK
	
	
func teardown_p2p() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:	
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()		
		
