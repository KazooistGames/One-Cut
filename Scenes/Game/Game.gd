class_name Game extends Node
'''
Abstraction level for highest tier of gameplay loop.

contains placeholders to be overriden.
funcs marked with '_' should not need changes.
'''

func map_builder(map_seed : int , map : Map):
	var rng = RandomNumberGenerator.new()
	rng.seed = map_seed
	await map.chunk_spawn(Vector2i.ZERO,  Vector2i(3, 3), rng.randi())	
