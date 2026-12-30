class_name Instance_Duel extends Instance


const GAMEPLAY_RESOLUTION := Vector2i(480, 270)
const DUEL_CHUNK_SIZE := Vector2i(6, 3)



func _physics_process(_delta: float) -> void:
	if not LocalInterface.my_guy:
		pass
	else:
		LocalInterface.camera.target_position = LocalInterface.my_guy.global_position
		

func client_setup():
	get_window().content_scale_size = GAMEPLAY_RESOLUTION
	LocalInterface.camera.global_position = Vector2i.ZERO
	LocalInterface.camera.scroll_speeds = Vector2.ONE * 15
	LocalInterface.camera.y_deadband.latch_delay = 0.5
	LocalInterface.camera.y_deadband.unlatch_delay = 3
	LocalInterface.camera.y_deadband.span = Guy.JUMP_BASE_HEIGHT * 2 + 1

	OneCut.quit_function = func(): OneCut.go_home()
	
	var logo = Sprite2D.new()
	logo.texture = load("res://_resources/logo.png")
	logo.global_position = World.map.get_chunk_center(Vector2i.UP)
	add_child(logo)
	
	
func server_build():
	var padding: Dictionary[Vector2i, Cell] = {
		Vector2i.UP: Cell.Sky_Templates[0],
		Vector2i.LEFT: Cell.Sky_Templates[0],
		Vector2i.RIGHT: Cell.Sky_Templates[0],
		Vector2i.DOWN: Cell.Ground_Templates[0],
		}
	var frontier_moves: Array[Vector2i] = []
	for i in range(2):
		var dir = Chunk.DIRECTIONS.pick_random()
		frontier_moves.append(dir)
	World.build_map(DUEL_CHUNK_SIZE, randi(), frontier_moves, padding) 
	
	#for peer_id in Session.players:	
		#var harness : PlayerHarness = Session.players[peer_id]
		#var spawn : Vector2i = World.map.bounding_rect.get_center() - Vector2i(0, 500)
		#print(spawn)
		#harness.path_to_guy = World.create_guy(peer_id, spawn).get_path()
