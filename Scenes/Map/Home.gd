class_name Home extends Map

const MAP_SIZE := Vector2i(12, 5)

@onready var home_guy : Guy = $Swordsman
@onready var home_harness : PlayerHarness = $PlayerHarness


func build(map_seed : int):
	reset.emit()
	var rng = RandomNumberGenerator.new()
	rng.seed = map_seed
	for chunk : Chunk in all_chunks.values():
			chunk.queue_free()
			all_chunks.erase(all_chunks.find_key(chunk))
			
	root_chunk = chunk_spawn(Vector2i.ZERO,  MAP_SIZE)	
	
	root_chunk.generate(rng.randi())
	await root_chunk.generated
	
	#guarantee dirt at bottom
	var ground_array : Array[Cell] = []
	ground_array.resize(MAP_SIZE.x)
	ground_array.fill(Cell.Ground_Templates.pick_random())
	root_chunk.fill(ground_array, MAP_SIZE - Vector2i.ONE, Vector2i.LEFT)
	
	#guarantee sky at top
	var sky_array : Array[Cell] = []
	sky_array.resize(MAP_SIZE.x)
	sky_array.fill(Cell.Sky_Templates.pick_random())
	root_chunk.fill(sky_array, Vector2i.ZERO, Vector2i.RIGHT)
	

	root_chunk.tile_over()
	await root_chunk.tiled
	built.emit()
	@warning_ignore("integer_division")
	home_guy.position = MAP_SIZE * Cell.SIZE / 2 * Vector2i(1, -1)
	LocalInterface.local_harness = home_harness

	
