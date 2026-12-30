class_name Map extends Node2D

'''
Provides chunk generation and editing API.
Handles replication.
'''

const CORNERS: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]

signal synced      # client: the snapshot has been built
signal completed   # server: the map is safe to send

var records: Array[Dictionary] = []  # spawn data for every chunk
var is_complete := false
# delete: var spawner

var edits := {} # chunk coords -> {cell coord: template index}
var chunk_size := Vector2i(4, 3)
var all_chunks : Dictionary[Vector2i, Chunk] = {}
var chunk_box : Node2D

var all_tiles: Dictionary[Vector2i, Tile] = {}


var raw_chunk_size: Vector2i:
	get():
		return chunk_size * Cell.SIZE

var bounding_rect: Rect2i:
	get():
		if all_chunks.is_empty():
			return Rect2i()
			
		var keys := all_chunks.keys()
		var rect := Rect2i(keys[0], Vector2i.ONE)
		
		for coord: Vector2i in keys:
			rect = rect.expand(coord)
			rect = rect.expand(coord + Vector2i.ONE) # Ensures inclusive size
		var cell_scale := chunk_size * Cell.SIZE
		return Rect2i(rect.position * cell_scale, rect.size * cell_scale)
		
@onready var chunk_prefab := preload("res://Scenes/Map/Chunk/chunk.tscn")


func _ready() -> void:
	chunk_box = Node2D.new()
	chunk_box.name = "ChunkBox"
	add_child(chunk_box)


#TODO: drop this when we dont need it any more
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("debug"):
		for chunk in all_chunks.values():
			toggle_tiles()


## server side data-creation, used to seed a replicated spawn
func create_chunk(coords: Vector2i, rng_seed: int, pins: Dictionary[Vector2i, Cell] = {}) -> void:
	assert(multiplayer.is_server())
	if all_chunks.has(coords):
		return

	var pin_data := {}
	for coord in pins:
		pin_data[coord] = Cell.Default_Templates.find(pins[coord])

	add_chunk.rpc({
		"coords": coords,
		"seed": rng_seed,
		"size": chunk_size,
		"constraints": build_constraints(coords),
		"pins": pin_data,
	})


# server only
func extrude_chunk(origin : Vector2i, direction : Vector2i, rng_seed : int, pins : Dictionary[Vector2i, Cell] = {}) -> Vector2i:
	assert(multiplayer.is_server())
	assert(all_chunks.has(origin) and direction in Chunk.DIRECTIONS)

	var coords := origin + direction
	while all_chunks.has(coords):
		coords += direction

	create_chunk(coords, rng_seed, pins)
	return coords
	
@rpc("authority", "call_local", "reliable")
func add_chunk(data: Dictionary) -> void:
	records.append(data)
	chunk_box.add_child(_build_chunk(data))

# replaces _spawn_chunk
func _build_chunk(data: Dictionary) -> Chunk:
	var coords: Vector2i = data.coords
	var chunk: Chunk = chunk_prefab.instantiate()
	chunk.name = "Chunk_%d_%d" % [coords.x, coords.y]
	chunk_size = data.size
	chunk.initialize(chunk_size)
	for c in data.constraints:
		chunk.add_virtual_constraint(c.coord, [Cell.Default_Templates[c.cell]], c.side)
	for coord in data.pins:
		chunk.set_cell(coord, Cell.Default_Templates[data.pins[coord]], true, true)
	chunk.generate(data.seed)  # must be synchronous
	chunk.position = coords * chunk_size * Cell.SIZE

	all_chunks[coords] = chunk
	apply_edits(coords)
	return chunk

# server: call once the whole map is built
@rpc("authority", "call_local", "reliable")
func complete() -> void:
	tile_all_cells()
	is_complete = true
	completed.emit()

func clear_chunks() -> void:
	_clear_all.rpc()


@rpc("any_peer", "reliable")
func request_snapshot() -> void:
	# called by clients, answered by server
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if not is_complete:
		await completed
	if id in multiplayer.get_peers():  # they may have left while waiting
		receive_snapshot.rpc_id(id, records, edits)


@rpc("authority", "reliable")
func receive_snapshot(new_records: Array, new_edits: Dictionary) -> void:
	_clear_local()
	edits = new_edits
	for data in new_records:
		add_chunk(data)
	complete()
	synced.emit()

@rpc("authority", "call_local", "reliable")
func _clear_all() -> void:
	_clear_local()


func _clear_local() -> void:
	for chunk in all_chunks.values():
		chunk.free()
	all_chunks.clear()
	records.clear()
	edits.clear()
	is_complete = false

func pad(side : Vector2i, cell : Cell):
	assert(side in Chunk.DIRECTIONS)
	var pins : Dictionary[Vector2i, Cell] = {}
	for x in chunk_size.x:
		for y in chunk_size.y:
			pins[Vector2i(x, y)] = cell

	var low : Vector2i = all_chunks.keys().reduce(func(a, b): return a.min(b))
	var high : Vector2i = all_chunks.keys().reduce(func(a, b): return a.max(b))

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
		create_chunk(start + along * i, 0, pins)

func margin(coords: Vector2i, side: Vector2i, template: Cell) -> void:
	assert(side in Chunk.DIRECTIONS)
	var strip: Dictionary[Vector2i, Cell] = {}
	var last: Vector2i = chunk_size - Vector2i.ONE
	var length: int = chunk_size.x if side.y != 0 else chunk_size.y

	for i in range(length):
		var cell_coords := Vector2i(i, i)
		if side.x != 0:
			cell_coords.x = last.x if side.x > 0 else 0
		if side.y != 0:
			cell_coords.y = last.y if side.y > 0 else 0
		strip[cell_coords] = template

	paint(coords, strip)

	
## Sever-level painter with ergonomic functions
func paint(coords : Vector2i, cells : Dictionary[Vector2i, Cell]):
	assert(multiplayer.is_server())
	var data := {}
	for cell_coord in cells:
		# we pass in a real cell, but find the index from default template list
		var index := Cell.Default_Templates.find(cells[cell_coord])
		if index == -1:
			push_error("Cell at %s is not a default template" % cell_coord)
			continue
		data[cell_coord] = index
	apply_paint.rpc(coords, data)
	
## asserts and replicates edit data
@rpc("authority", "call_local", "reliable")
func apply_paint(coords : Vector2i, data : Dictionary):
	edits.get_or_add(coords, {}).merge(data, true)
	if all_chunks.has(coords):
		apply_edits(coords)

## Used by RPCs and MultiplayerSpawners to assert hand-carved content into chunks
func apply_edits(coords : Vector2i):
	for cell_coord in edits.get(coords, {}):
		var cell_value := Cell.Default_Templates[edits[coords][cell_coord]]
		all_chunks[coords].set_cell(cell_coord, cell_value)
		
func build_constraints(coords : Vector2i) -> Array:
	var constraints := []
	for side in Chunk.DIRECTIONS:
		if not all_chunks.has(coords + side):
			continue
		var neighbor := all_chunks[coords + side]
		for across in neighbor.edge_coords(-side):
			if neighbor.grid_cells.has(across):
				var coord := across + side * (chunk_size - Vector2i.ONE)
				var cell := Cell.Default_Templates.find(neighbor.grid_cells[across])
				constraints.append({"coord": coord, "side": side, "cell": cell})
	return constraints


func get_chunk_center(coords : Vector2i) -> Vector2i:
	if not all_chunks.has(coords):
		push_error("Map chunk coords not found: %s" % coords)
		return Vector2i.ZERO
		
	var global_offset := coords * raw_chunk_size
	var local_offset := raw_chunk_size / 2
	return global_offset + local_offset
	
func get_global_cell(pos: Vector2i) -> Cell:
	var chunk_pos := Vector2i((Vector2(pos) / Vector2(chunk_size)).floor())
	var chunk: Chunk = all_chunks.get(chunk_pos)
	if chunk == null:
		return null
	return chunk.grid_cells.get(pos - chunk_pos * chunk_size)

func refresh_tile(pos: Vector2i) -> void:
	if all_tiles.has(pos):
		all_tiles[pos].queue_free()
	var tile: Tile = preload("res://Scenes/Map/Tile/tile.tscn").instantiate()
	tile.apply(pos)
	add_child(tile)
	all_tiles[pos] = tile

### Tiles just one chunk, doing its best on borders. Can cause overlap or improper rendering if adjacent chunks are tiled this way. Prefer using tile_all_cells().
#func tile_chunk(chunk_pos: Vector2i) -> void:
	#var origin := chunk_pos * chunk_size
	#for x in range(-1, chunk_size.x):
		#for y in range(-1, chunk_size.y):
			#refresh_tile(origin + Vector2i(x, y))

## Tiles over every cell in a chunk agnostic way - should lead to most accurate, 1-for-1 render.
func tile_all_cells() -> void:
	clear_all_tiles()
	var positions := {}  # used as a set, so duplicates collapse
	for chunk_pos in all_chunks:
		for local in all_chunks[chunk_pos].grid_cells:
			var cell_pos: Vector2i = chunk_pos * chunk_size + local
			for corner in CORNERS:
				positions[cell_pos - corner] = true

	for pos in positions:
		refresh_tile(pos)
		
func clear_all_tiles() -> void:
	for tile : Tile in all_tiles.values():
		tile.queue_free()
	all_tiles.clear()
		
		
func toggle_tiles():
	for coord in all_tiles:
		all_tiles[coord].toggle_visibility()
