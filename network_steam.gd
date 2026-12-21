extends Node

const APP_ID = 5930570

const PACKET_READ_LIMIT: int = 32

var lobby_data
var current_lobby_id: int = 0
var lobby_members: Array = []
var lobby_members_max: int = 8
var lobby_vote_kick: bool = false
var steam_id: int = 0
var steam_username: String = ""


var user_id : int = 0
var username : String = ''

var is_valid : bool = false


func _init() -> void:
	print("Initializing Steam Module")	
	var init_response : Dictionary = Steam.steamInitEx(APP_ID)

	if init_response['status'] > 0:
		print("failed to init steam!")
		#get_tree().quit()
		
	else:	
		print(Steam.getBetaInfo())
		user_id = Steam.getSteamID()
		username = Steam.getPersonaName()
		is_valid = Steam.isSubscribed()
		print("Logged in as UserID %s" % user_id + ', ' + username)


func _ready() -> void:
	if Steam.get_steam_init_result()["status"] != Steam.STEAM_API_INIT_RESULT_OK:
		push_error("Steam failed to initialize.")
		return

	multiplayer.connection_failed.connect(teardown_p2p)
	multiplayer.server_disconnected.connect(teardown_p2p)
	Steam.join_requested.connect(_on_lobby_join_requested)
	Steam.lobby_joined.connect(_on_lobby_joined)
	Steam.lobby_match_list.connect(_on_lobby_match_list)
	Steam.initRelayNetworkAccess()

	var args: PackedStringArray = OS.get_cmdline_args()
	var idx: int = args.find("+connect_lobby")
	if idx != -1 and idx + 1 < args.size():
		var lobby_id: int = int(args[idx + 1])
		if lobby_id > 0:
			print("Command line lobby ID: %s" % lobby_id)
			join_lobby(lobby_id)


	
func _process(delta) -> void:
	if Steam.get_steam_init_result()['status'] == 0:
		Steam.run_callbacks()
			

func _on_lobby_match_list(these_lobbies: Array) -> void:
	# loop lobbies
	# inspect metadata
	# compile candidates
	# join best one (if available)
	return
		
				
func create_lobby() -> void:
	if current_lobby_id == 0:	# Make sure a lobby is not already set
		Steam.createLobby(Steam.LOBBY_TYPE_PUBLIC, lobby_members_max)
		var results = await Steam.lobby_created
		if results[0] == 1:
			current_lobby_id = results[1]
			print("Created a lobby: %s" % current_lobby_id)
			Steam.setLobbyJoinable(current_lobby_id, true)
			Steam.setLobbyData(current_lobby_id, "name", username)
			Steam.setLobbyData(current_lobby_id, "mode", "KazooistGames test")

		
func join_lobby(remote_lobby_id: int) -> void:
	print("Attempting to join lobby %s" % remote_lobby_id)
	lobby_members.clear()	# Clear any previous lobby members lists
	Steam.joinLobby(remote_lobby_id)	# Make the lobby join request to Steam
	print(Steam.getLobbyData(remote_lobby_id, 'name'))
	
	
func _on_lobby_joined(remote_lobby_id: int, _permissions: int, _locked: bool, response: int) -> void:
	if response == Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		current_lobby_id = remote_lobby_id
		get_lobby_members()
		var host_id = Steam.getLobbyOwner(int(current_lobby_id))
		if host_id != user_id: #lobby joined gets called if you create the lobby, avoid crashing!
			join_p2p(host_id)	
	else:
		print("Failed to join this chat room: %s" % response)
	
	
func _on_lobby_join_requested(this_lobby_id: int, friend_id: int) -> void:
	var owner_name: String = Steam.getFriendPersonaName(friend_id)
	print("Joining %s's lobby..." % owner_name)
	join_lobby(this_lobby_id)
	
	
func leave_lobby() -> void:
	if current_lobby_id == 0:
		return	
	Steam.leaveLobby(current_lobby_id)	# Send leave request to Steam
	current_lobby_id = 0
	for this_member in lobby_members:	# Close session with all users
		if this_member['steam_id'] != steam_id:	# Make sure this isn't your Steam ID
			Steam.closeP2PSessionWithUser(this_member['steam_id'])		
	lobby_members.clear()


func get_lobby_members() -> void:
	lobby_members.clear()
	var num_of_members: int = Steam.getNumLobbyMembers(current_lobby_id)
	for this_member in range(0, num_of_members):	# Get the data of these players from Steam
		var member_steam_id: int = Steam.getLobbyMemberByIndex(current_lobby_id, this_member)
		var member_steam_name: String = Steam.getFriendPersonaName(member_steam_id)
		lobby_members.append({"steam_id":member_steam_id, "steam_name":member_steam_name})


func host_p2p() -> Error:
	teardown_p2p()
	create_lobby()
	var peer := SteamMultiplayerPeer.new()
	peer.server_relay = true
	var error_code := peer.create_host(0)
	if error_code != OK:
		return error_code
	multiplayer.multiplayer_peer = peer
	return OK


func join_p2p(host_id: int) -> Error:
	teardown_p2p()
	var peer := SteamMultiplayerPeer.new()
	var error_code := peer.create_client(host_id, 0)
	if error_code != OK:
		return error_code
	multiplayer.multiplayer_peer = peer
	return OK


func teardown_p2p() -> void:
	if current_lobby_id != 0:
		Steam.leaveLobby(current_lobby_id)
		current_lobby_id = 0
	if multiplayer.multiplayer_peer == null:
		return
	if multiplayer.multiplayer_peer is SteamMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
