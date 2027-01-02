extends Node

'''
Core module. Primary game session lifecycle lives here.
'''
 
#TODO: map/scene management based on Session lifecycle signals


const MAX_PLAYERS := 2
const DUEL_IDLE_TIMEOUT := 60.0

signal loading()
signal loaded()

enum RENDER_ORDER{
	TILE_BACKGROUND,
	TILE_FOREGROUND,
	OBSTACLE,
	GUY,
	FOLIAGE
}

## Global collision layers for the game
enum LAYER{
	## hard-boundaries
	BOUNDARY = 1, 		
	## generated map
	TERRAIN = 1 << 1, 	
	## smaller proc-gen geometry
	OBSTACLE = 1 << 2,
	## one-way collision 
	PEDASTAL = 1 << 3,	
	GUY = 1 << 5, 
}


var quit_function
var _loading := false

func _ready():
	World.spawned_guy.connect(_handle_guy_spawn)
	Session.player_joined.connect(_handle_player_join)
	Session.player_left.connect(_handle_player_left)
	Session.was_reset.connect(World.clear)

#func _process(delta: float) -> void:
	#if not LocalInterface.harness:
		#pass
		#
	#elif not LocalInterface.my_guy:
		#pass
		#
	#else:
		#var my_guy = LocalInterface.my_guy
		#var bushes : Array[Node] = get_tree().get_nodes_in_group("Bush")
		#for bush in bushes:
			#bush.Transparent = bush.inhabitants.has()
		#var guys : Array[Node] = get_tree().get_nodes_in_group("Guy")
		#for other_guy in guys:
			#if other_guy == my_guy:
				#pass
			#else:
				#other_guy.sprite.visible = true
				#for concealment in other_guy.Concealments:
					#if concealment == null:
						#continue
					#elif not my_guy.Concealments.has(concealment):
						#other_guy.sprite.visible = false
			
func duel() -> void:
	if is_loading():
		push_warning("Already loading something!")
		return
	World.clear()
	var err: Error = await Session.try_join()
	if err and err != ERR_SKIP:
		err = Session.try_host()
	if err != ERR_SKIP:
		_load_instance(Instance_Duel.new())
	else:
		push_error("Could not load duel: %s" % err)


func go_home() -> void:
	if is_loading():
		push_warning("Already loading something!")
		return

	Session.start_local()
	await _load_instance(Instance_Hub.new())

	
func _load_instance(next: Instance) -> void:
	# close the curtains

	_loading = true
	LocalInterface.toggle_menu(false)
	LocalInterface.toggle_cursor_capture(false)
	LocalInterface.fade_out()
	await LocalInterface.faded_out
	loading.emit()

	# changing of the guards
	var old := Instance.active
	if old:
		old.get_parent().remove_child(old)  # runs _exit_tree now
		old.queue_free()
	add_child(next)

	if multiplayer.is_server():
		# INITIAL BUILD FOR A NEW SESSION
		await next.server_build()
		next.on_player_ready(1)
	else:
		# THIS IS WHERE ALL LOADING HAS TO HAPPEN FOR CLIENTS
		World.map.snapshot_request.rpc_id(1) 
		await World.map.synchronized
		
		# TRIGGERED ONLY ONCE WE ARE READY TO PLAY
		_client_ready.rpc_id(1)
	
	# LOCAL-SPECIFIC SETUP
	await next.client_setup()

	# open the curtains back up
	loaded.emit()
	LocalInterface.fade_in()
	await LocalInterface.faded_in
	LocalInterface.toggle_menu(false)
	_loading = false


@rpc("any_peer", "reliable")
func _client_ready() -> void:
	if multiplayer.is_server() and Instance.active:
		Instance.active.on_player_ready(multiplayer.get_remote_sender_id())


func _handle_player_join(player_id : int):
	if player_id == multiplayer.get_unique_id():
		LocalInterface.player = Session.all_players[player_id]

func _handle_player_left(player_id : int):
	#This technically should not ever happen unless we are tearing down back to title
	#assert(player_id != multiplayer.get_unique_id())
	if player_id == multiplayer.get_unique_id():
		LocalInterface.player = null
	if is_multiplayer_authority():
		World.destroy_guy(player_id)


func _handle_guy_spawn(id : int, guy : Guy):
	if not is_instance_valid(guy):
		return
	var harness = Session.all_players.get(id)
	if not is_instance_valid(harness):
		return
	harness.guy = guy
	return


func is_booting() -> bool:
	return Instance.active == null

func is_loading() -> bool:
	return _loading

func is_playing() -> bool:
	return not(is_booting() or is_loading())
	

		
		
