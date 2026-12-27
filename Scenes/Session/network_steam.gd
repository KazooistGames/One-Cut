extends Node

const APP_ID = 5930570


var lobby_data
var current_lobby_id: int = 0
var lobby_members: Array = []


var local_user_id : int = 0
var username : String = ''



func _init() -> void:
	print("Initializing Steam Module")	
	var init_response : Dictionary = Steam.steamInitEx(APP_ID)

	if init_response['status'] > 0:
		print("failed to init steam!")
	else:	
		print(Steam.getBetaInfo())
		local_user_id = Steam.getSteamID()
		username = Steam.getPersonaName()
		print("Logged in as UserID %s" % local_user_id + ', ' + username)


func _ready() -> void:

	if Steam.get_steam_init_result()["status"] != Steam.STEAM_API_INIT_RESULT_OK:
		push_error("Steam failed to initialize.")
		return

	multiplayer.connection_failed.connect(teardown_p2p)
	multiplayer.server_disconnected.connect(teardown_p2p)
	Steam.join_requested.connect(_on_lobby_join_requested)
	Steam.lobby_chat_update.connect(_on_lobby_chat_updated)
	Steam.initRelayNetworkAccess()

	var args: PackedStringArray = OS.get_cmdline_args()
	var idx: int = args.find("+connect_lobby")
	if idx != -1 and idx + 1 < args.size():
		while Steam.getRelayNetworkStatus()["avail"] != Steam.NETWORKING_AVAILABILITY_CURRENT:
			await Steam.relay_network_status # cold boot, let steam datagram system come online
		var lobby_id: int = int(args[idx + 1])
		if lobby_id > 0:
			print("Command line lobby ID: %s" % lobby_id)
			join_p2p(lobby_id)


	
func _process(_delta) -> void:
	if Steam.get_steam_init_result()['status'] == 0:
		Steam.run_callbacks()
						

func list_lobbies() -> Array:
	if Steam.get_steam_init_result()['status'] != 0:
		return []
	Steam.requestLobbyList()
	var results = await Steam.lobby_match_list
	return results
		
func update_lobby_members():
	lobby_members.clear()
	var num_of_members: int = Steam.getNumLobbyMembers(current_lobby_id)
	for this_member in range(0, num_of_members):	# Get the data of these players from Steam
		var member_steam_id: int = Steam.getLobbyMemberByIndex(current_lobby_id, this_member)
		var member_steam_name: String = Steam.getFriendPersonaName(member_steam_id)
		lobby_members.append({"steam_id":member_steam_id, "steam_name":member_steam_name})
		
			
func join_p2p(remote_lobby_id: int) -> Error:
	if remote_lobby_id == current_lobby_id:
		push_warning("Attempted to join lobby you are already in %s" % remote_lobby_id)
		return FAILED
	print("Attempting to join lobby %s" % remote_lobby_id)
	teardown_p2p()
	Steam.joinLobby(remote_lobby_id)	# Make the lobby join request to Steam
	var results = await Steam.lobby_joined
	if results[3] != Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		push_warning("Failed to join this chat room: %s" % results[3])
		return FAILED

	current_lobby_id = results[0]
	update_lobby_members()
	
	var peer := SteamMultiplayerPeer.new()
	peer.server_relay = false

	var error := peer.connect_to_lobby(current_lobby_id)
	if error == OK:
		multiplayer.multiplayer_peer = peer
	else:
		teardown_p2p()
		push_warning("Failed to connect to lobby %s: %s" % [remote_lobby_id, error])
		
	return error
	

func host_p2p(data : Dictionary[String,String]) -> Error:
	teardown_p2p()
	Steam.createLobby(Steam.LOBBY_TYPE_PUBLIC, OneCut.MAX_PLAYERS)
	var results = await Steam.lobby_created
	if results[0] != 1:
		push_warning("Failed to create new steam lobby: %s" % [results])
		return FAILED
		
	current_lobby_id = results[1]
	print("Created a lobby: %s" % current_lobby_id)
	Steam.setLobbyJoinable(current_lobby_id, true)
	for key in data.keys():	
		Steam.setLobbyData(current_lobby_id, key, data[key])

	var peer := SteamMultiplayerPeer.new()
	peer.server_relay = false
	var error_code := peer.create_host(0)
	if error_code != OK:
		teardown_p2p()
		return error_code
		
	multiplayer.multiplayer_peer = peer
	return OK


func teardown_p2p() -> void:
	if current_lobby_id != 0:
		Steam.leaveLobby(current_lobby_id)	
		current_lobby_id = 0
		lobby_members.clear()
	if multiplayer.multiplayer_peer is SteamMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _on_lobby_join_requested(this_lobby_id: int, friend_id: int) -> void:
	var owner_name: String = Steam.getFriendPersonaName(friend_id)
	print("Joining %s's lobby..." % owner_name)
	join_p2p(this_lobby_id)
	
	
func _on_lobby_chat_updated(lobby_id: int, _changed_id: int, _making_change_id: int, _chat_state: int):
	if lobby_id == current_lobby_id:
		update_lobby_members()
		

		
