extends Node2D

'''
Encapsulates map and character lifecycle.
Provides server-level logic and game-domain specific map generation
'''
#TODO: Add parallaxing system

const DEBUG := true

signal reset
signal spawned_guy(id, guy)

## all_guys assigned mapped by ID (typically player/peer_id)
var all_guys : Dictionary[int, Guy] = {}
var all_trees : Array[Arbor] = []
var all_boundaries : Array[StaticBody2D] = []

## actual map we have built right now
@onready var map : Map = $Map
@onready var guy_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn") 
@onready var guy_spawner : MultiplayerSpawner = $GuySpawner
@onready var tree_prefab := preload("res://Scenes/foliage/Tree.tscn")
@onready var tree_spawner : MultiplayerSpawner = $TreeSpawner


func _ready() -> void:
	guy_spawner.spawn_function = _spawn_guy
	tree_spawner.spawn_function = _spawn_tree
	map.completed.connect(_on_map_completed)


# server or offline: empty the world, e.g. when going home
func clear() -> void:
	for id in all_guys.keys():
		destroy_guy(id)
	for tree in all_trees:
		tree.queue_free()
	_clear_barriers()
	all_boundaries.clear()
	map.clear_chunks()
	reset.emit()
	
func build_map(chunk_size: Vector2i, rng_seed: int, frontier_moves: Array = [], padding : Dictionary[Vector2i, Cell] = {}) -> void:
	assert(multiplayer.is_server())
	map.chunk_size = chunk_size
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var frontier := Vector2i.ZERO
	map.create_chunk(frontier, rng.randi())
	for direction in frontier_moves:
		frontier = map.extrude_chunk(frontier, direction, rng.randi())
	#TODO: connect call-back to attempt a tree spawn every time we pad sky
	map.chunked.connect(create_tree)
	_pad_map(padding)
	map.chunked.disconnect(create_tree)
	map.complete.rpc()


func _on_map_completed() -> void:
	_clear_barriers()
	var rect := map.bounding_rect
	var thickness := Cell.SIZE.x
	var size := Vector2i(thickness, rect.size.y * 2)
	var x := rect.get_center().x
	var y := rect.get_center().y
	@warning_ignore("integer_division")
	_add_barrier(Vector2i(rect.position.x - thickness / 2, y), size)
	@warning_ignore("integer_division")
	_add_barrier(Vector2i(rect.end.x + thickness / 2, y), size)
	@warning_ignore("integer_division")
	_add_barrier(Vector2i(x, rect.end.y + thickness /2), Vector2i(rect.size.x * 2, thickness))
	
	

# contains the full business logic for map padding, for now.
func _pad_map(padding : Dictionary[Vector2i, Cell] = {}):
	#TODO: fix this! right now looks like we are just not taking 
	assert(not map.all_chunks.is_empty())
	var dir_pins : Dictionary[Vector2i, Dictionary]
	for dir : Vector2i in padding.keys():
		dir_pins[dir] = {} as Dictionary[Vector2i, Cell]
	for x in map.chunk_size.x:
		for y in map.chunk_size.y:
			var coords = Vector2i(x,y)
			for dir : Vector2i in dir_pins:
				dir_pins[dir][coords] = padding[dir]

	var low : Vector2i = map.all_chunks.keys().reduce(func(a, b): return a.min(b))
	var high : Vector2i = map.all_chunks.keys().reduce(func(a, b): return a.max(b))
	for y in range(low.y, high.y+1): # loop top to bottom first to create sides
		var filtered_coords = map.all_chunks.keys().filter(func(key): return key.y == y)
		var coords = filtered_coords.max()
		if dir_pins.has(Vector2i.LEFT):
			var left_pins = dir_pins.get(Vector2i.LEFT)
			var cursor = coords.x
			if DEBUG:
				print("World padding LEFT from %s" % coords)
			while(cursor >= low.x): 
				cursor = map.extrude_chunk(coords, Vector2i.LEFT, 0, left_pins).x
	
		if dir_pins.has(Vector2i.RIGHT):
			var right_pins = dir_pins.get(Vector2i.RIGHT)
			var cursor = coords.x
			if DEBUG:
				print("World padding RIGHT from %s" % coords)
			while(cursor <= high.x):
				cursor = map.extrude_chunk(coords, Vector2i.RIGHT, 0, right_pins).x	
				
	# Recalculate these to account for the changes made above
	low = map.all_chunks.keys().reduce(func(a, b): return a.min(b))
	high = map.all_chunks.keys().reduce(func(a, b): return a.max(b))			
	for x_coord in range(low.x, high.x+1): # loop left to right to create top and bottom
		# filter down to all matching chunks in this column
		var filtered_coords = map.all_chunks.keys().filter(func(key): return key.x == x_coord)
		# get the "bottom" chunk, aka highest y in this column
		var coords = filtered_coords.max()
		# pad upward with sky first, guaranteeing we patch holes with sky in a robust way
		if dir_pins.has(Vector2i.UP):
			var up_pins = dir_pins.get(Vector2i.UP)
			if DEBUG:
				print("World padding UP from %s" % coords)
			var cursor = coords.y
			while(cursor >= low.y): 
				cursor = map.extrude_chunk(coords, Vector2i.UP, 0, up_pins).y
				
		if dir_pins.has(Vector2i.DOWN):
			var down_pins = dir_pins.get(Vector2i.DOWN)
			if DEBUG:
				print("World padding DOWN from %s" % coords)
			var cursor = coords.y
			while(cursor <= high.y): 
				cursor = map.extrude_chunk(coords, Vector2i.DOWN, 0, down_pins).y


func _add_barrier(pos: Vector2i, size: Vector2i) -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	var body := StaticBody2D.new()
	body.collision_layer = OneCut.LAYER.BOUNDARY
	body.collision_mask = OneCut.LAYER.GUY
	body.position = pos
	body.add_child(collider)
	add_child(body)
	all_boundaries.append(body)

func _clear_barriers():
	for body in all_boundaries:
		body.queue_free()

func get_spawn_point() -> Vector2i:
	@warning_ignore("integer_division")
	return (map.bounding_rect.position / 2) * Vector2i(1, -1)


func create_guy(guy_id : int, spawn_point : Vector2i):
	var data := {
		'id' : guy_id,
		'position' : spawn_point
	}
	return guy_spawner.spawn(data)
	

func destroy_guy(id: int) -> void:
	if all_guys.has(id):
		var guy := all_guys[id]
		guy.get_parent().remove_child(guy)  # frees up the name right away
		guy.queue_free()


func _spawn_guy(data: Dictionary) -> Guy:
	var id: int = data.id
	var new_guy: Guy = guy_prefab.instantiate()
	new_guy.name = "Guy_%s" % id
	print("%s: spawning guy %s" % [get_multiplayer_authority(), new_guy.name])
	new_guy.position = data.position
	all_guys[id] = new_guy
	new_guy.tree_exiting.connect(_free_guy.bind(id), CONNECT_ONE_SHOT)
	spawned_guy.emit(id, new_guy)
	return new_guy
		

func _free_guy(guy_id : int):
	var guy = all_guys.get(guy_id)
	if is_instance_valid(guy):
		print("%s: freeing guy %s" % [get_multiplayer_authority(), guy.name])
	assert(all_guys.has(guy_id))
	all_guys.erase(guy_id)	
	return
	

func create_tree(chunk : Chunk):
	#TODO: make this into a working system for finding coherent spawn coords
	var global_offset : Vector2i = map.all_chunks.find_key(chunk) * map.chunk_size
	var viable_coords : Array[Vector2i] = chunk.grid_cells.keys().filter(
		func(coord: Vector2i): 
			var cell : Cell = chunk.grid_cells[coord]
			if cell.Tag == Cell.Biomes.ground:
				var above := map.get_global_cell(coord + global_offset + Vector2i.UP)
				return false if not above else above.Tag == Cell.Biomes.sky
			if cell.Tag == Cell.Biomes.sky:
				var below := map.get_global_cell(coord + global_offset + Vector2i.DOWN)
				return false if not below else below.Tag == Cell.Biomes.ground
	)
	if viable_coords.is_empty():
		return
	var cell_coords : Vector2i = viable_coords.pick_random()
	var global_origin : Vector2i = (global_offset + cell_coords) * Cell.SIZE
	if chunk.grid_cells[cell_coords].Tag == Cell.Biomes.sky:
		global_origin += Vector2i(Cell.SIZE.x/2, Cell.SIZE.y * 0.75)
	else:
		global_origin += Vector2i(Cell.SIZE.x/2, -Cell.SIZE.y * 0.25) 
	var data = {
		'position': global_origin,
		'height': 3,
		'rng_seed' : randi()
	}
	var new_tree = tree_spawner.spawn(data)
	return new_tree

func _spawn_tree(data):
	var new_tree : Arbor = tree_prefab.instantiate()
	new_tree.position = data.position
	new_tree.generate(data.rng_seed)
	new_tree.tree_exited.connect(_free_tree.bind(new_tree))
	all_trees.append(new_tree)
	print("Spawned Tree: %s" % data)
	return new_tree

func _free_tree(tree : Arbor):
	print("Despawned Tree: %s" % tree)
	assert(all_trees.has(tree))
	all_trees.erase(tree)
	if is_instance_valid(tree) and not tree.is_queued_for_deletion():
		tree.queue_free()
