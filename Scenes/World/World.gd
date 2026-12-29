extends Node2D

'''
Encapsulates map and character lifecycle.
Provides server-level logic and game-domain specific map generation
'''
#TODO: Add parallaxing system


signal built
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
	spawner.despawned.connect(_free_guy)
	
	
func build_map(chunk_size : Vector2i, rng_seed : int, frontier_moves : Array = [], padding : Dictionary[Vector2i, Cell] = {}, margins : Dictionary[Vector2i, Cell] = {}):
	if not multiplayer.is_server():
		return
	clear_barriers.rpc()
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
	
	#TODO: apply margins?
	
	#get boundaries of the map
	var top_left = map.bounding_rect.position
	var bottom_right = map.bounding_rect.end
	var size = map.bounding_rect.size
	var center = map.bounding_rect.get_center()
	var thickness = Cell.SIZE.x # cells are squares, pick arbitrary side
	
	## we multiply the longest side by 2 so that people cant easily escape the map
	#bottom boundary
	#add_barrier(Vector2i(center.x, bottom_right.y + thickness/2), Vector2i(size.x * 2, thickness))
	#left boundary
	@warning_ignore("integer_division")
	add_barrier.rpc(Vector2i(top_left.x - thickness/2, center.y), Vector2i(thickness, size.y * 2))
	#right boundary
	@warning_ignore("integer_division")
	add_barrier.rpc(Vector2i(bottom_right.x + thickness/2, center.y), Vector2i(thickness, size.y * 2))
	
	built.emit()
	
	

@rpc("authority", "call_local", "reliable")
func add_barrier(pos : Vector2i, size : Vector2i,):
	#create static body colliders
	var body := StaticBody2D.new()
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collider.shape = shape
	body.collision_layer = OneCut.LAYER.BOUNDARY
	body.collision_mask = OneCut.LAYER.GUY
	body.add_child(collider)
	body.position = pos
	add_child(body)
	#size colliders appropriately
	#position colliders
	#configure colliders
	return
	
@rpc("authority", "call_local", "reliable")
func clear_barriers():
	for body : StaticBody2D in boundaries:
		body.queue_free()	
	boundaries.clear()
	return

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
	
	
