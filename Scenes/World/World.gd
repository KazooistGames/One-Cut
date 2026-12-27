extends Node2D

'''
Encapsulates map and character lifecycle.

'''

signal built
signal reset

## Guys assigned mapped by ID (typically player/peer_id)
var guys : Dictionary[int, Guy] = {}

## actual map we have built right now
@onready var map : Map = $Map
@onready var guy_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn") 

## MultiplayerSpawner for characters
@onready var spawner : MultiplayerSpawner = $MultiplayerSpawner

func _ready() -> void:
	spawner.spawned.connect(handle_guy_spawned)
	spawner.despawned.connect(handle_guy_despawned)

func _spawn_guy(data):
	var id = data['id']
	var new_guy = guy_prefab.instantiate()
	new_guy.name = "Guy_%s" % id
	new_guy.position = get_spawn_point(data)
	guys[id] = new_guy
	print("%s: spawned %s" % [multiplayer.get_unique_id(), new_guy.name])
	return new_guy
		
func _despawn_guy(guy_id : int):
	var guy : Guy = guys[guy_id]
	if guy:
		guy.queue_free()
	
	
func get_spawn_point(data) -> Vector2i:
	@warning_ignore("integer_division")
	return (map.root_chunk.actual_size * Cell.SIZE / 2) * Vector2i(1, -1)
	
	
func handle_guy_spawned(node : Node):	
	return
func handle_guy_despawned(node : Node):
	return
	
	
func build_map(chunk_size : Vector2i, frontier_moves : Array[Vector2i], rng_seed : int):
	if not multiplayer.is_server():
		return
	map.clear_chunks()
	map.chunk_size = chunk_size
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed

	var frontier := Vector2i.ZERO
	map.create_chunk(frontier, rng.randi())
	for direction in frontier_moves:
		frontier = map.extrude_chunk(frontier, direction, rng.randi())

	pad_side(Vector2i.UP, Cell.Sky_Templates[0])
	pad_side(Vector2i.LEFT, Cell.Sky_Templates[0])
	pad_side(Vector2i.RIGHT, Cell.Sky_Templates[0])
	pad_side(Vector2i.DOWN, Cell.Ground_Templates[0])
	
	
func pad_side(side : Vector2i, cell : Cell):
	assert(side in Chunk.DIRECTIONS)
	var pins : Dictionary[Vector2i, Cell] = {}
	for x in map.chunk_size.x:
		for y in map.chunk_size.y:
			pins[Vector2i(x, y)] = cell

	var low : Vector2i = map.all_chunks.keys().reduce(func(a, b): return a.min(b))
	var high : Vector2i = map.all_chunks.keys().reduce(func(a, b): return a.max(b))

	# the line of chunk coords just outside that side
	var start := low
	if side == Vector2i.RIGHT:
		start.x = high.x
	elif side == Vector2i.DOWN:
		start.y = high.y
	start += side

	var along := Vector2i(absi(side.y), absi(side.x))
	var length := high.x - low.x + 1 if side.y != 0 else high.y - low.y + 1
	for i in length:
		map.create_chunk(start + along * i, 0, pins)
