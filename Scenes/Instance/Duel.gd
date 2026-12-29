class_name Instance_Duel extends Instance

const DUEL_CHUNK_SIZE := Vector2i(4, 3)


func _physics_process(delta: float) -> void:
	if not LocalInterface.my_guy:
		pass
	else:
		LocalInterface.camera.target_position = LocalInterface.my_guy.global_position
		

func setup():
	var session_error = await Session.join_private()
	if session_error:
		await Session.create_private()
		
	var padding: Dictionary[Vector2i, Cell] = {
		Vector2i.UP: Cell.Sky_Templates[0],
		Vector2i.DOWN: Cell.Ground_Templates[0],
		Vector2i.LEFT: Cell.Sky_Templates[0],
		Vector2i.RIGHT: Cell.Sky_Templates[0],
		}
	var frontier_moves: Array[Vector2i] = []
	for i in range(3):
		var dir = Chunk.DIRECTIONS.pick_random()
		frontier_moves.append(dir)
	World.build_map(DUEL_CHUNK_SIZE, randi(), frontier_moves, padding) 
	
	for peer_id in Session.players:	
		var harness : PlayerHarness = Session.players[peer_id]
		var spawn : Vector2i = World.map.bounding_rect.get_center() - Vector2i(0, 500)
		print(spawn)
		harness.path_to_guy = World.create_guy(peer_id, spawn).get_path()
		
	get_window().content_scale_size =  World.map.raw_chunk_size
	LocalInterface.camera.global_position = Vector2i.ZERO
	LocalInterface.toggle_menu(false)

	OneCut.quit_function = func(): OneCut.go_home()
	
	var logo = Sprite2D.new()
	logo.texture = load("res://_resources/logo.png")
	logo.global_position = World.map.get_chunk_center(Vector2i.UP)
	add_child(logo)
	
