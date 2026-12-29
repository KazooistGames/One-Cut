extends Node2D

'''
Encapsulates map and character lifecycle.
Provides clean API for server-level logic and ensures proper replication to clients.
'''

signal built
signal reset

## all_guys assigned mapped by ID (typically player/peer_id)
var all_guys : Dictionary[int, Guy] = {}

## actual map we have built right now
@onready var map : Map = $Map
@onready var guy_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn") 

## MultiplayerSpawner for characters
@onready var spawner : MultiplayerSpawner = $MultiplayerSpawner

func _ready() -> void:
	spawner.spawn_function = _spawn_guy
	spawner.despawned.connect(_free_guy)
	
func build_map(chunk_size : Vector2i, rng_seed : int, frontier_moves : Array = [], padding : Dictionary = {}):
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
	
	for dir in padding.keys():
		var cell :  Cell = padding[dir]
		map.pad(dir, cell)
		
	built.emit()


func get_spawn_point() -> Vector2i:
	@warning_ignore("integer_division")
	return (map.bounding_rect.position / 2) * Vector2i(1, -1)


func create_guy(guy_id : int, spawn_point : Vector2i):
	var data := {
		'id' : guy_id,
		'position' : spawn_point
	}
	return spawner.spawn(data)
	

func destroy_guy(id : int):
	if all_guys.has(id):
		all_guys[id].queue_free()
		

func _spawn_guy(data):
	var id = data['id']
	var new_name = "Guy_%s" % id
	print("%s: spawning guy %s" % [multiplayer.get_unique_id(), new_name])
	var new_guy = guy_prefab.instantiate()
	new_guy.name = new_name
	new_guy.position = data['position']
	all_guys[id] = new_guy
	return new_guy
		

func _free_guy(node : Node):
	print("%s: freeing guy %s" % [get_multiplayer_authority(), node.name])
	var guy_id : int = all_guys.find_key(node)
	assert(all_guys.has(guy_id))
	all_guys.erase(guy_id)	
	return
	
	
