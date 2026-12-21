extends Node


'''
provides ergonomic ethernet networking API and a little bit of lifecycle management
'''

const PORT : int = 9999
const MAX_CONNECTIONS : int = 2


func _ready() -> void:
	multiplayer.connection_failed.connect(teardown_p2p)
	multiplayer.server_disconnected.connect(teardown_p2p)
	

func host_p2p() -> Error:
	teardown_p2p()
	var peer := ENetMultiplayerPeer.new()
	var error_code := peer.create_server(PORT, MAX_CONNECTIONS)
	if error_code: 
		return error_code
	multiplayer.multiplayer_peer = peer
	return OK


func join_p2p(ip_address) -> Error:
	teardown_p2p()
	var peer := ENetMultiplayerPeer.new()
	var error_code = peer.create_client(ip_address, PORT)
	if error_code: 
		return error_code
	else:
		multiplayer.multiplayer_peer = peer
	return OK
	
	
func teardown_p2p() -> void:
	if multiplayer.multiplayer_peer == null:
		return
	elif not multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		return
		
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()		
		
