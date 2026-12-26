extends Node2D

'''
Encapsulates map and character lifecycle.
Provides API to ensure clean synchronization.
Leaves explicit generation business logic to outside callers (i.e. map func calls)
'''

## actual map we have built right now
var map : Map

## Guys assigned mapped by ID (typically player/peer_id)
var guys : Dictionary[int, Guy] = {}

## Called by build, injects 'self' as only Map parameter
var builder_function : Callable
var rng : RandomNumberGenerator

var spawner : MultiplayerSpawner

@onready var guy_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn") 
@onready var map_prefab := preload("res://Scenes/Map/map.tscn")

func _ready() -> void:
	#TODO: consider taking the guy prefab path as a data key
	guy_prefab = load("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn")
	spawner = MultiplayerSpawner.new()
	add_child(spawner)
	spawner.spawn_path = get_path()
	spawner.spawn_function = _spawn_guy
	map = Map.new()
	add_child(map)
	map.builder_function = map_builder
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
		
func build(world_seed : int, builder_function : Callable):
	reset.emit()
	rng = RandomNumberGenerator.new()
	rng.seed = world_seed
	map.teardown()
			
	if builder_function.is_valid():
		await builder_function.call()
	
	root_chunk.tile_over()
	await root_chunk.tiled
	built.emit()
	
	
func get_spawn_point(data) -> Vector2i:
	@warning_ignore("integer_division")
	return (map.root_chunk.actual_size * Cell.SIZE / 2) * Vector2i(1, -1)
	
func map_builder():
	map.root_chunk = map.chunk_spawn(Vector2i.ZERO,  Vector2i(4, 4))	
	map.root_chunk.generate(map.rng.randi())
	await map.root_chunk.generated
	
func handle_guy_spawned(node : Node):	
	return
func handle_guy_despawned(node : Node):
	return
