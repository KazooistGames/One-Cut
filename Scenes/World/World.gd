extends Node2D

'''
Encapsulates map and character lifecycle.
Provides server-level logic and game-domain specific map generation
'''
#TODO: Add parallaxing system

signal reset

## all_guys assigned mapped by ID (typically player/peer_id)
var all_guys : Dictionary[int, Guy] = {}
var boundaries : Array[StaticBody2D] = []

## actual map we have built right now
@onready var map : Map = $Map
@onready var guy_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn") 
## MultiplayerSpawner for characters
@onready var spawner : MultiplayerSpawner = $MultiplayerSpawner


func _ready() -> void:
	spawner.spawn_function = _spawn_guy
	map.completed.connect(_on_map_completed)
	
	
func build_map(chunk_size: Vector2i, rng_seed: int, frontier_moves: Array = [], padding: Dictionary[Vector2i, Cell] = {}) -> void:
	assert(multiplayer.is_server())
	clear()
	map.chunk_size = chunk_size
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var frontier := Vector2i.ZERO
	map.create_chunk(frontier, rng.randi())
	for direction in frontier_moves:
		frontier = map.extrude_chunk(frontier, direction, rng.randi())
	for dir in padding:
		map.pad(dir, padding[dir])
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
	
	
# server or offline: empty the world, e.g. when going home
func clear() -> void:
	for id in all_guys.keys():
		destroy_guy(id)
	_clear_barriers()
	map.clear_chunks()
	reset.emit()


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
	boundaries.append(body)


func _clear_barriers() -> void:
	for body in boundaries:
		body.queue_free()
	boundaries.clear()


func get_spawn_point() -> Vector2i:
	@warning_ignore("integer_division")
	return (map.bounding_rect.position / 2) * Vector2i(1, -1)


func create_guy(guy_id : int, spawn_point : Vector2i):
	var data := {
		'id' : guy_id,
		'position' : spawn_point
	}
	return spawner.spawn(data)
	

func destroy_guy(id: int) -> void:
	if all_guys.has(id):
		var guy := all_guys[id]
		guy.get_parent().remove_child(guy)  # frees up the name right away
		guy.queue_free()
		print("%s: freeing guy %s" % [1, guy.name])


func _spawn_guy(data: Dictionary) -> Guy:
	var id: int = data.id
	var guy: Guy = guy_prefab.instantiate()
	guy.name = "Guy_%s" % id
	print("%s: spawning guy %s" % [get_multiplayer_authority(), guy.name])
	guy.position = data.position
	all_guys[id] = guy
	guy.tree_exiting.connect(func():
		if all_guys.get(id) == guy:
			all_guys.erase(id))
	return guy
		

func _free_guy(node : Node):
	print("%s: freeing guy %s" % [get_multiplayer_authority(), node.name])
	var guy_id : int = all_guys.find_key(node)
	assert(all_guys.has(guy_id))
	all_guys.erase(guy_id)	
	return
	
	
