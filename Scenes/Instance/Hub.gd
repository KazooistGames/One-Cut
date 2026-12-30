class_name Instance_Hub extends Instance

const HUB_CHUNK_SIZE := Vector2i(12, 4)
const HUB_IDLE_TIMEOUT := 10.0

var idling := false
	
func _process(_delta: float) -> void:
	if idling:
		if LocalInterface.idle_timer < HUB_IDLE_TIMEOUT:
			release_idle()
	elif LocalInterface.idle_timer >= HUB_IDLE_TIMEOUT:
		go_idle()


func go_idle():
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	LocalInterface.camera.target_position = World.map.get_chunk_center(Vector2i.UP)
	idling = true
	
func release_idle():
	LocalInterface.camera.target_position = World.map.get_chunk_center(Vector2i.ZERO)
	idling = false


func client_setup():
	get_window().content_scale_size =  World.map.raw_chunk_size
	LocalInterface.camera.global_position = World.map.raw_chunk_size / 2
	LocalInterface.toggle_menu(false)
	LocalInterface.idle_timer = HUB_IDLE_TIMEOUT
	
	# Keep an eye on this - it should be multiplayer safe but only because its contrived
	var logo = Sprite2D.new()
	logo.texture = load("res://_resources/logo_up.png")
	logo.global_position = World.map.get_chunk_center(Vector2i.UP)
	add_child(logo)
	
	OneCut.quit_function = func(): 
		LocalInterface.fade_out()
		await LocalInterface.faded_out
		get_tree().quit()

func server_build():
	var padding: Dictionary[Vector2i, Cell] = {
		Vector2i.UP: Cell.Sky_Templates[0],
		Vector2i.DOWN: Cell.Ground_Templates[0]
		}
	World.build_map(HUB_CHUNK_SIZE, randi(), [], padding) 
	
	for peer_id in Session.players:	
		var harness : PlayerHarness = Session.players[peer_id]
		var spawn : Vector2i = World.map.bounding_rect.get_center() - Vector2i(0, 500)
		print(spawn)
		harness.path_to_guy = World.create_guy(peer_id, spawn).get_path()
		
