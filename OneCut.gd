extends Node

'''
Core module. Primary game session lifecycle lives here.
'''
 
#TODO: map/scene management based on Session lifecycle signals


const MAX_PLAYERS := 2
const DUEL_IDLE_TIMEOUT := 60.0

signal loading()
signal loaded()


# collision layers:
enum LAYER{
	BOUNDARY = 1,
	TERRAIN = 1 << 1,
	OBSTACLES = 1 << 2,
	GUY = 1 << 5,
}


var quit_function

var _loading := false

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
		
	var err: Error = await Session.try_join()
	if err and err != ERR_SKIP:
		err = Session.try_host()
	if err != ERR_SKIP:
		load_instance(Instance_Duel.new())


func go_home() -> void:
	if is_loading():
		push_warning("Already loading something!")
		return
	Session.start_local()
	await load_instance(Instance_Hub.new())


func is_booting() -> bool:
	return Instance.active == null
	

func is_loading() -> bool:
	return _loading

func is_playing() -> bool:
	return not(is_booting() or is_loading())
	
	
# Main (not Instance)
func load_instance(next: Instance) -> void:
	
	# close the curtains
	_loading = true
	LocalInterface.fade_out()
	await LocalInterface.faded_out
	loading.emit()

	var old := Instance.active
	if old:
		old.get_parent().remove_child(old)  # runs _exit_tree now
		old.queue_free()
	add_child(next)


	if multiplayer.is_server():
		await next.server_build()
		next.on_player_ready(1)
	else:
		World.map.request_snapshot.rpc_id(1)
		await World.map.synced
		_client_ready.rpc_id(1)
	
	await next.client_setup()

	# open the curtains back up
	loaded.emit()
	LocalInterface.fade_in()
	await LocalInterface.faded_in
	_loading = false

@rpc("any_peer", "reliable")
func _client_ready() -> void:
	if multiplayer.is_server() and Instance.active:
		Instance.active.on_player_ready(multiplayer.get_remote_sender_id())
		
		
