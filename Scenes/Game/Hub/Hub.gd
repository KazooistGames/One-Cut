class_name HubWorld extends Game

const MAP_SIZE := Vector2i(12, 5)
	

func play(game_seed: int):
	await super(game_seed)	
	
	var hub_harness = load("res://Scenes/PlayerHarness/PlayerHarness.tscn").instantiate() as PlayerHarness
	add_child(hub_harness)
	LocalInterface.harness = hub_harness
	
	var hub_guy = load("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn").instantiate() as Guy
	add_child(hub_guy)
	hub_guy.position = get_spawn_point(null)
	hub_harness.path_to_guy = hub_guy.get_path()
	LocalInterface.camera.target_guy = hub_guy
	

func map_builder():
	map.root_chunk = map.chunk_spawn(Vector2i.ZERO,  MAP_SIZE)	
	
	map.root_chunk.generate(map.rng.randi())
	await map.root_chunk.generated
	
	#guarantee dirt at bottom
	var ground_array : Array[Cell] = []
	ground_array.resize(MAP_SIZE.x)
	ground_array.fill(Cell.Ground_Templates.pick_random())
	map.root_chunk.fill(ground_array, MAP_SIZE - Vector2i.ONE, Vector2i.LEFT)
	
	#guarantee sky at top
	var sky_array : Array[Cell] = []
	sky_array.resize(MAP_SIZE.x)
	sky_array.fill(Cell.Sky_Templates.pick_random())
	map.root_chunk.fill(sky_array, Vector2i.ZERO, Vector2i.RIGHT)
	
	print(global_position)



	
