class_name DuelWorld extends Game

#TODO: create business logic for gamemode spawning


func map_builder(map_seed : int, map : Map):
	# cannot rely on global rng since this is a coroutine	
	var rng = RandomNumberGenerator.new()
	rng.seed = map_seed		
	await map.chunk_spawn(Vector2i.ZERO, Chunk.DEFAULT_SIZE, rng.randi())	
	#update_viewport_container_bounds()
	
	await map.root_chunk.generated
	await map.chunk_extrude(Vector2i.ZERO, Vector2i.LEFT, rng.randi())
	await map.chunk_extrude(Vector2i.ZERO, Vector2i.RIGHT, rng.randi())

	
	# FINAL COLLAPSE INTO ONE GRID/CHUNK
	var temp_chunk_iterator : Array[Chunk] = map.all_chunks.values().duplicate()
	for chunk : Chunk in temp_chunk_iterator:
		if chunk != map.root_chunk:
			map.chunk_absorb(map.root_chunk, chunk)
			
	var bottom_row := map.root_chunk.get_cell_row(map.root_chunk.corner_max.y)
	if bottom_row.any(func(cell : Cell) : return cell.Tag == Cell.Biomes.underground):
		map.root_chunk.extend(Vector2i.UP, 1, Cell.Underground_Template_Set.pick_random())

	#TODO: check for actual need to extend wings to improve intentionality of map
	map.root_chunk.extend(Vector2i.LEFT, 2, Cell.Sky_Templates.pick_random())
	map.root_chunk.extend(Vector2i.RIGHT, 2, Cell.Sky_Templates.pick_random())
	map.root_chunk.extend(Vector2i.DOWN, 5, Cell.Sky_Templates.pick_random())
