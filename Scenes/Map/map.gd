class_name Map extends Node2D

var all_chunks : Dictionary[Vector2i, Chunk] = {}
var chunk_box : Node2D
var root_chunk : Chunk


signal built
signal reset
	
	
@onready var chunk_prefab = preload("res://Scenes/Map/Chunk/chunk.tscn")
func _ready() -> void:
	chunk_box = Node2D.new()
	add_child(chunk_box)
	#built.connect(Lobby.spawn_player)
	#reset.connect(Lobby.despawn_players)
	
	
#TODO: rebuild this into some sort of testing harness outside the core code
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("enter"):
		build()
	if event.is_action_pressed("interact"):
		if root_chunk:
			root_chunk.toggle_tiles()


func build():
	reset.emit()
	for chunk : Chunk in all_chunks.values():
			chunk.queue_free()
			all_chunks.erase(all_chunks.find_key(chunk))
			
	root_chunk = spawn_chunk(Vector2i.ZERO, Vector2i(12, 4) )	
	root_chunk.generate()
	await root_chunk.generated
	root_chunk.tile_over()
	await root_chunk.tiled
	built.emit()


func get_spawn_point() -> Vector2i:
	#TODO: create a proper spawning system
	@warning_ignore("integer_division")
	return root_chunk.actual_size * Cell.SIZE / 2 * Vector2i(1, -1)
	
	
func spawn_chunk(chunk_coordinates : Vector2i, chunk_size : Vector2i, coordinate_offset := Vector2i.ZERO, cell_templates := Cell.Default_Templates) -> Chunk:
	var new_chunk : Chunk = chunk_prefab.instantiate()
	chunk_box.add_child(new_chunk)
	new_chunk.cell_templates = cell_templates
	new_chunk.initialize(chunk_size, coordinate_offset)	
	new_chunk.position = chunk_coordinates * (chunk_size + coordinate_offset) * Cell.SIZE
	all_chunks[chunk_coordinates] = new_chunk
	return new_chunk
	

func extrude_chunk(origin_chunk_coords : Vector2i, direction : Vector2i, cell_templates := Cell.Default_Templates) -> Chunk:
	assert(all_chunks.has(origin_chunk_coords))
	assert([Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].has(direction))
	var base = all_chunks[origin_chunk_coords]
	var source_border_cells : Array[Cell]
	var seed_cell_start_coord : Vector2i
	var seed_cell_increment : Vector2i
	match direction:
		Vector2i.UP:
			source_border_cells = base.get_cell_row(base.corner_min.y)
			seed_cell_start_coord = Vector2i(base.corner_min.x, base.corner_max.y)
			seed_cell_increment = Vector2i(1, 0)
		Vector2i.DOWN:
			source_border_cells = base.get_cell_row(base.corner_max.y)
			seed_cell_start_coord = Vector2i(base.corner_min.x, base.corner_min.y)
			seed_cell_increment = Vector2i(1, 0)
		Vector2i.LEFT:
			source_border_cells = base.get_cell_column(base.corner_min.x)
			seed_cell_start_coord = Vector2i(base.corner_max.x, base.corner_min.y)
			seed_cell_increment = Vector2i(0, 1)
		Vector2i.RIGHT:
			source_border_cells = base.get_cell_column(base.corner_max.x)
			seed_cell_start_coord = Vector2i(base.corner_min.x, base.corner_min.y)
			seed_cell_increment = Vector2i(0, 1)
			
	var new_coords := origin_chunk_coords + direction		
	var new_chunk = spawn_chunk(new_coords, base.actual_size, base.corner_min, cell_templates)	
	new_chunk.fill(source_border_cells, seed_cell_start_coord, seed_cell_increment)	
	return new_chunk
	
	
func absorb_chunk(target : Chunk, victim : Chunk):
	#var target_chunk_coord : Vector2i = all_chunks.find_key(target)
	var vore_chunk_coord : Vector2i = all_chunks.find_key(victim)
	@warning_ignore("integer_division")
	var cell_coordinate_offset := Vector2i(victim.position - target.position) / Cell.SIZE
	for coord in victim.grid_cells:
		target.collapse_cell(coord + cell_coordinate_offset, victim.grid_cells[coord])
	victim.queue_free()
	all_chunks.erase(vore_chunk_coord)
	return
		
