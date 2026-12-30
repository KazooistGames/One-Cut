class_name Chunk extends Node2D

#const DEFAULT_SIZE := Vector2i(4,3)
const MAX_CONTRADICTIONS := 200 # arbitrary, tune it
const DIRECTIONS : Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

signal collapsed_cell
signal initialized
signal generated(success: bool)
signal tiled

var size := Vector2i.ZERO
var pinned_cells : Dictionary[Vector2i, Cell]
var cell_templates : Array[Cell] = Cell.Default_Templates
var grid_cells : Dictionary[Vector2i, Cell]
var grid_candidates : Dictionary[Vector2i, Array]
var grid_tiles : Dictionary[Vector2i, Tile]
var virtual_constraints : Dictionary[Vector2i, Array]
var entropy_propagation_queue : Array[Vector2i] = []
var contradictions := 0
var contradiction_coordinates := Vector2i.ZERO
var total_contradictions := 0

var corner_min : Vector2i:
	get():
		return grid_candidates.keys().reduce(func(a, b): return a.min(b))

var corner_max : Vector2i:
	get():
		return grid_candidates.keys().reduce(func(a, b): return a.max(b))

## area by number of cells
var actual_size : Vector2i:
	get():
		return corner_max - corner_min + Vector2i.ONE


# --- Setup and generation ---

func initialize(new_size : Vector2i, offset := Vector2i.ZERO):
	for child in get_children():
		child.queue_free()
	grid_cells.clear()
	grid_candidates.clear()
	grid_tiles.clear()
	virtual_constraints.clear()
	entropy_propagation_queue.clear()
	pinned_cells.clear()
	contradiction_coordinates = Vector2i.ZERO
	contradictions = 0
	size = new_size
	for x in range(offset.x, size.x + offset.x):
		for y in range(offset.y, size.y + offset.y):
			init_cell(Vector2i(x, y))
	initialized.emit()

func init_cell(coordinates : Vector2i):
	grid_candidates[coordinates] = cell_templates.duplicate()

func generate(rng_seed : int):
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	repropagate()
	while grid_cells.size() < grid_candidates.size():
		if total_contradictions > MAX_CONTRADICTIONS:
			generated.emit(false)
			return
		perform_wave_collapse_round(rng)
		#if async:
			#await get_tree().process_frame
	generated.emit(true)


	
# --- Wave function collapse ---

func perform_wave_collapse_round(rng : RandomNumberGenerator):
	var options := lowest_entropy_coordinates()
	var coordinates := options[rng.randi_range(0, options.size() - 1)]
	var candidates := grid_candidates[coordinates]

	if candidates.is_empty():
		handle_contradiction(coordinates)
		return

	set_cell(coordinates, candidates[rng.randi_range(0, candidates.size() - 1)])
	drain_queue()

func lowest_entropy_coordinates() -> Array[Vector2i]:
	var results : Array[Vector2i] = []
	var best := cell_templates.size()
	for coord in grid_candidates:
		if coord in grid_cells:
			continue
		var count := grid_candidates[coord].size()
		if count < best:
			best = count
			results = [coord]
		elif count == best:
			results.append(coord)
	return results

# write it and tell the neighbors (generation)
func set_cell(coord : Vector2i, cell : Cell, propagate := true, pin := false):
	grid_cells[coord] = cell
	grid_candidates[coord] = [cell]
	if pin:
		pinned_cells[coord] = cell
	if grid_tiles.has(coord):
		refresh_tile(coord)
	if propagate:
		queue_neighbors(coord)
		if grid_cells.size() == grid_candidates.size():
			collapsed_cell.emit()
			
	#cell.render(self, coord * Cell.SIZE)


func refresh_tile(coord : Vector2i):
	grid_tiles[coord].queue_free()
	var tile : Tile = load("res://Scenes/Map/Tile/tile.tscn").instantiate()
	tile.apply(self, coord)
	grid_tiles[coord] = tile

# --- Propagation ---

func valid_neighbor_offsets(coordinates : Vector2i) -> Array[Vector2i]:
	return DIRECTIONS.filter(func(dir): return grid_candidates.has(coordinates + dir))

func queue_neighbors(coordinates : Vector2i):
	for offset in valid_neighbor_offsets(coordinates):
		var neighbor := coordinates + offset
		if neighbor not in grid_cells and neighbor not in entropy_propagation_queue:
			entropy_propagation_queue.append(neighbor)

func drain_queue():
	while not entropy_propagation_queue.is_empty():
		calculate_entropy(entropy_propagation_queue.pop_front())

func calculate_entropy(coordinates : Vector2i):
	if coordinates in grid_cells:
		return
	var before := grid_candidates[coordinates].size()

	for offset in valid_neighbor_offsets(coordinates):
		var neighbor := grid_candidates[coordinates + offset]
		if not neighbor.is_empty(): # don't spread a contradiction
			apply_constraint(coordinates, neighbor, offset)
	for constraint in virtual_constraints.get(coordinates, []):
		apply_constraint(coordinates, constraint[0], constraint[1])

	var count := grid_candidates[coordinates].size()
	if count == before:
		return
	if count == 0:
		push_warning("Contradiction at %s, depth %s" % [coordinates, contradictions])
	elif count == 1:
		set_cell(coordinates, grid_candidates[coordinates][0])
	else:
		queue_neighbors(coordinates)

func apply_constraint(coordinates : Vector2i, constraints : Array, offset : Vector2i):
	grid_candidates[coordinates] = grid_candidates[coordinates].filter(
		func(candidate): return constraints.any(
			func(option): return candidate.fits(option, offset)))

func add_virtual_constraint(coordinates : Vector2i, cells : Array, offset : Vector2i):
	if not virtual_constraints.has(coordinates):
		virtual_constraints[coordinates] = []
	virtual_constraints[coordinates].append([cells, offset])


# --- Backtracking ---

func handle_contradiction(coordinates : Vector2i):
	total_contradictions += 1 # new, only reset in generate()
	if coordinates == contradiction_coordinates:
		contradictions += 1
	else:
		contradiction_coordinates = coordinates
		contradictions = 0
	backtrack_cell_neighbors(coordinates)
	repropagate()
	

func backtrack_cell_neighbors(coordinates : Vector2i, depth := 0):
	for offset in valid_neighbor_offsets(coordinates):
		var neighbor := coordinates + offset
		if neighbor in grid_cells and neighbor not in pinned_cells:
			grid_cells.erase(neighbor)
			if depth < contradictions:
				backtrack_cell_neighbors(neighbor, depth + 1)


func repropagate():
	entropy_propagation_queue.clear()
	for coord in grid_candidates:
		if coord not in grid_cells:
			init_cell(coord)
			entropy_propagation_queue.append(coord)
	drain_queue()


# --- Tiles ---

func tile_over():
	var tile_prefab := load("res://Scenes/Map/Tile/tile.tscn")
	# starts from -1 so that we always tile over the leading-edge cells
	for x in range(-1, size.x):
		for y in range(-1, size.y):
			var coord := Vector2i(x, y)
			var new_tile : Tile = tile_prefab.instantiate()
			new_tile.apply(self, coord)
			add_child(new_tile)
			grid_tiles[coord] = new_tile
	tiled.emit()

func toggle_tiles():
	for coord in grid_tiles:
		grid_tiles[coord].toggle_visibility()


# --- Tiles ---

func edge_coords(side : Vector2i) -> Array[Vector2i]:
	var low := corner_min
	var high := corner_max
	var results : Array[Vector2i] = []
	for coord in grid_candidates:
		if (side == Vector2i.LEFT and coord.x == low.x) \
				or (side == Vector2i.RIGHT and coord.x == high.x) \
				or (side == Vector2i.UP and coord.y == low.y) \
				or (side == Vector2i.DOWN and coord.y == high.y):
			results.append(coord)
	return results
