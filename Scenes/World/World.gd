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
	spawner.spawn_function = _spawn_guy
	spawner.spawned.connect(handle_guy_spawned)
	spawner.despawned.connect(handle_guy_despawned)
	


func build_map(chunk_size : Vector2i, rng_seed : int, frontier_moves : Array = [], padding := true):
	if not multiplayer.is_server():
		return
	
	map.clear_chunks()
	reset.emit()
	map.chunk_size = chunk_size
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed

	var frontier := Vector2i.ZERO
	map.create_chunk(frontier, rng.randi())
	for direction in frontier_moves:
		frontier = map.extrude_chunk(frontier, direction, rng.randi())

	
	if padding:
		map.pad(Vector2i.UP, Cell.Sky_Templates[0])
		map.pad(Vector2i.LEFT, Cell.Sky_Templates[0])
		map.pad(Vector2i.RIGHT, Cell.Sky_Templates[0])
		map.pad(Vector2i.DOWN, Cell.Ground_Templates[0])
		
	built.emit()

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
	print("%s: Spawned %s" % [get_multiplayer_authority(), node.name])	
	return
func handle_guy_despawned(node : Node):
	print("%s: Despawned %s" % [get_multiplayer_authority(), node.name])	
	return
	
	
