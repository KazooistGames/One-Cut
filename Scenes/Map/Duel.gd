class_name Duel extends Map

	
func build(map_seed : int):
	reset.emit()
	# cannot rely on global rng since this is a coroutine
	var rng = RandomNumberGenerator.new()
	rng.seed = map_seed
	for chunk : Chunk in all_chunks.values():
		chunk.queue_free()
		all_chunks.erase(all_chunks.find_key(chunk))

			
	root_chunk = chunk_spawn(Vector2i.ZERO, Chunk.DEFAULT_SIZE )	
	root_chunk.generate(rng.randi())
	#update_viewport_container_bounds()
	
	await root_chunk.generated
	var left = chunk_extrude(Vector2i.ZERO, Vector2i.LEFT)
	var right = chunk_extrude(Vector2i.ZERO, Vector2i.RIGHT)

	left.generate(rng.randi())
	await left.generated 

	right.generate(rng.randi())
	await right.generated  
	
	# FINAL COLLAPSE INTO ONE GRID/CHUNK
	var temp_chunk_iterator : Array[Chunk] = all_chunks.values().duplicate()
	for chunk : Chunk in temp_chunk_iterator:
		if chunk != root_chunk:
			chunk_absorb(root_chunk, chunk)
			
	var bottom_row := root_chunk.get_cell_row(root_chunk.corner_max.y)
	if bottom_row.any(func(cell : Cell) : return cell.Tag == Cell.Biomes.underground):
		root_chunk.extend(Vector2i.UP, 1, Cell.Underground_Template_Set.pick_random())

	#TODO: check for actual need to extend wings to improve intentionality of map
	root_chunk.extend(Vector2i.LEFT, 2, Cell.Sky_Templates.pick_random())
	root_chunk.extend(Vector2i.RIGHT, 2, Cell.Sky_Templates.pick_random())
	root_chunk.extend(Vector2i.DOWN, 5, Cell.Sky_Templates.pick_random())

	root_chunk.tile_over()
	await root_chunk.tiled
	built.emit()
