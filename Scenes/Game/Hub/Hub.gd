class_name Hub extends Game

const MAP_SIZE := Vector2i(12, 5)
	
func setup(rng_seed : int):
	return

func map_builder(map_seed : int , map : Map):
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	
	var chunk = map.spawn_chunk(Vector2i.ZERO, rng.randi())	
	chunk.generate(rng.randi(),false)
	var sky : Cell = Cell.Sky_Templates[rng.randi_range(0, Cell.Sky_Templates.size() - 1)]
	var ground : Cell = Cell.Ground_Templates[rng.randi_range(0, Cell.Ground_Templates.size() - 1)]


	for x in MAP_SIZE.x:
		chunk.collapse_cell(Vector2i(x, 0), sky, true)
		chunk.collapse_cell(Vector2i(x, MAP_SIZE.y - 1), ground, true)



	
