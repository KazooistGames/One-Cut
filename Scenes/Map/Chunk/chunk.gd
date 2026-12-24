class_name Chunk extends Node2D

const DEFAULT_SIZE := Vector2i(6,4)

signal collapsed_cell
signal initialized
signal generated
signal tiled

var random : RandomNumberGenerator

var entropy_propagation_queue : Array[Vector2i] = []
var grid_cells : Dictionary[Vector2i, Cell]
var grid_candidates : Dictionary[Vector2i, Array]
var contradictions := 0
var contradiction_coordinates := Vector2i.ZERO
var grid_tiles : Dictionary[Vector2i, Tile]

var corner_min : Vector2i :
	get():
		var min_x := (INF); var min_y := (INF)
		for coord : Vector2i in grid_candidates.keys():
			min_x = min(min_x, coord.x)
			min_y = min(min_y, coord.y)
		corner_min = Vector2i(int(min_x), int(min_y))
		return corner_min

var corner_max : Vector2i :
	get():
		var max_x := int(-INF); var max_y := int(-INF)
		for coord : Vector2i in grid_candidates.keys():
			max_x = max(max_x, coord.x)
			max_y = max(max_y, coord.y)
		corner_max = Vector2i(max_x, max_y)
		return corner_max

## area by number of cells
var actual_size : Vector2i :
	get():
		actual_size =  Vector2i(corner_max.x - corner_min.x + 1, corner_max.y - corner_min.y + 1)
		return actual_size
			
var cell_templates : Array[Cell] = Cell.Default_Templates
		



func initialize(size : Vector2i, offset := Vector2i.ZERO):
	grid_cells.clear()
	for child in get_children():
		child.queue_free()
	#grid_labels.clear()
	grid_candidates.clear()
	for x in range(offset.x, size.x + offset.x):
		for y in range(offset.y, size.y + offset.y):
			init_cell(Vector2i(x, y))
					
	initialized.emit()

	
func generate(map_seed : int):
	#TODO: seed RNG, use it instead of global
	var rng = RandomNumberGenerator.new()
	rng.seed = map_seed
	while grid_cells.size() < grid_candidates.size():
		perform_wave_collapse_round(rng)
		await get_tree().process_frame
	generated.emit()	


func tile_over():
	var tile_prefab := load("res://Scenes/Map/Tile/tile.tscn")
	for coord : Vector2i in grid_cells.keys():
		var new_tile : Tile = tile_prefab.instantiate()
		new_tile.apply(self, coord)
		grid_tiles[coord] = new_tile
		await get_tree().process_frame
	tiled.emit()

func toggle_tiles():
	for coord : Vector2i in grid_cells.keys():
		if not grid_tiles.has(coord):
			continue
		grid_tiles[coord].toggle_visibility()
		
func perform_wave_collapse_round(rng : RandomNumberGenerator):
	# Find the uncollapsed cells with the fewest candidates and pick one at random
	
	var low_entropy_candidates = lowest_entropy_coordinates()
	var random_index = rng.randi_range(0, low_entropy_candidates.size()-1)
	var collapse_coordinates = low_entropy_candidates[random_index]
	
	if grid_candidates[collapse_coordinates].size() == 0:
		push_warning(collapse_coordinates, ' cannot be collapsed: options not present')
		if collapse_coordinates == contradiction_coordinates: 
			#if we start getting stuck again, remove this check and always + contradictions, only reset when re-initing
			contradictions += 1
		else:
			contradiction_coordinates = collapse_coordinates
			contradictions = 0
		backtrack_cell_neighbors(collapse_coordinates)
		return

	#pick a random viable template from virtual cells
	var chosen_template = grid_candidates[collapse_coordinates].pick_random()
	collapse_cell(collapse_coordinates, chosen_template)
	# recalculate grid entropy
	while not entropy_propagation_queue.is_empty():
		calculate_entropy(entropy_propagation_queue.pop_front())			
	

func lowest_entropy_coordinates() -> Array[Vector2i]:
	var results : Array[Vector2i] = []
	if not grid_candidates.is_empty():	
		#init search with no-entropy size
		var best_entropy : int = Cell.Default_Templates.size()
		# iterate all uncollapsed tiles
		for coord in grid_candidates:
			if coord in grid_cells:
				continue
			var count = grid_candidates[coord].size()
			if count < best_entropy:
				best_entropy = count
				results = [coord]
			elif count == best_entropy:
				results.append(coord)
	
	return results


func init_cell(coordinates):	
	# Duplicate the full template list for this cell
	grid_candidates[coordinates] = cell_templates.duplicate()
	
	# For debugging: show entropy (number of candidates)
	#var new_label := Label.new()
	#new_label.text = str(cell_templates.size())
	#new_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	#new_label.position = coordinates * Cell.SIZE
	## Save label and add to viewport
	#grid_labels[coordinates] = new_label
	#add_child(new_label)


func collapse_cell(coordinates : Vector2i, chosen : Cell, inhibit_entropy := false):

	grid_cells[coordinates] = chosen
	grid_candidates[coordinates] = [chosen]

	#var tile : Node = chosen.render()
	#if tile != null:
		#add_child(tile)
		#tile.position = coordinates * Cell.SIZE
	
	if grid_cells.size() == grid_candidates.size():
		collapsed_cell.emit()
	
	if inhibit_entropy:
		return
		
	for neighbor_offset in valid_neighbor_offsets(coordinates):
		var neighbor_coordinates = coordinates + neighbor_offset
		if not neighbor_coordinates in grid_cells:		
			entropy_propagation_queue.push_back(coordinates + neighbor_offset)
		
		
func valid_neighbor_offsets(coordinates : Vector2i) -> Array[Vector2i]:
	var results : Array[Vector2i] = []
	if coordinates.x > corner_min.x:
		results.append(Vector2i.LEFT)
	if coordinates.x < corner_max.x:
		results.append(Vector2i.RIGHT)
	if coordinates.y > corner_min.y:
		results.append(Vector2i.UP)
	if coordinates.y < corner_max.y:
		results.append(Vector2i.DOWN)
	return results	
		
	
func calculate_entropy(coordinates : Vector2i):
	# if this is already collapsed or calculated, skip
	if coordinates not in grid_candidates:
		print(coordinates, ' already collapsed')
		return
		
	var needs_removed = []
	var neighbor_offsets = valid_neighbor_offsets(coordinates)
	for candidate : Cell in grid_candidates[coordinates]:
		for offset in neighbor_offsets:
			var has_a_match = false
			for neighbor_option in grid_candidates[coordinates + offset]:
				if neighbor_option == null:
					continue
				elif candidate.fits(neighbor_option, offset):
					has_a_match = true
					break
			if has_a_match:
				pass
			elif candidate in needs_removed:
				pass
			else:
				needs_removed.append(candidate)
				break

	#no change to candidates, no propagation needed
	if needs_removed.size() == 0:
		return	
		
	# make entropy updates
	for candidate in needs_removed:
		grid_candidates[coordinates].erase(candidate)
	#grid_labels[coordinates].text = str(grid_candidates[coordinates].size())
	
	#determine socket rules, collapse if we can
	if grid_candidates[coordinates].size() == 1:
		collapse_cell(coordinates, grid_candidates[coordinates][0])
	elif grid_candidates[coordinates].size() == 0:
		push_warning("Contradiction at %s, depth %s" % [coordinates, contradictions])
		return
	
	#propagate changes to neighbors
	for relative_position in neighbor_offsets:
		var neighbor_coords = coordinates + relative_position
		if neighbor_coords not in entropy_propagation_queue: #de-duplicate
			entropy_propagation_queue.append(neighbor_coords)
			#print('propagating ', neighbor_coords)
			
func backtrack_cell_neighbors(coordinates, depth=0):
	var neighbor_offsets = valid_neighbor_offsets(coordinates)
	for offset in neighbor_offsets:
		var neighbor_coordinates = coordinates + offset
		if neighbor_coordinates in grid_cells:
			grid_cells.erase(neighbor_coordinates)
			grid_candidates[neighbor_coordinates] = Cell.Default_Templates.duplicate()
			entropy_propagation_queue.push_back(coordinates)
			if depth < contradictions:
				backtrack_cell_neighbors(neighbor_coordinates, depth+1)
	grid_candidates[coordinates] = Cell.Default_Templates.duplicate()
			
			
func get_cell_row(y_index : int) -> Array[Cell]:
	if y_index > corner_max.y or y_index < corner_min.y:
		push_warning("invalid chunk row index")
		return []
	var results : Array[Cell] = []
	var coordinates := Vector2i(0, y_index)
	for x in range(corner_min.x, corner_max.x):
		coordinates.x = x
		results.append(grid_cells[coordinates])
	return results
	
	
func get_cell_column(x_index : int) -> Array[Cell]:
	if x_index > corner_max.x or x_index < corner_min.x:
		push_warning("invalid chunk column index")
		return []
	var results : Array[Cell] = []
	var coordinates := Vector2i(x_index, 0)
	for y in range(corner_min.y, corner_max.y):
		coordinates.y = y
		results.append(grid_cells[coordinates])
	return results


func extend(direction : Vector2i, count : int = 1, fill_cell : Cell = null):
	assert([Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].has(direction))
	assert(count >= 1)
	var edge : Vector2i
	var increment : Vector2i
	var corner_range : int
	match direction:
		Vector2i.UP:
			edge = Vector2i(corner_min.x, corner_max.y)
			increment = Vector2i(1, 0)
			corner_range = corner_max.x - corner_min.x	+ 1
		Vector2i.DOWN:
			edge = Vector2i(corner_min.x, corner_min.y)
			increment = Vector2i(1, 0)
			corner_range = corner_max.x - corner_min.x + 1
		Vector2i.LEFT:
			edge = Vector2i(corner_max.x, corner_min.y)
			increment = Vector2i(0, 1)
			corner_range = corner_max.y - corner_min.y + 1
		Vector2i.RIGHT:
			edge = Vector2i(corner_min.x, corner_min.y)
			increment = Vector2i(0, 1)
			corner_range = corner_max.y - corner_min.y + 1
						
	var coordinates := edge - direction	
	for i in (corner_range):
		init_cell(coordinates)
		if fill != null:
			collapse_cell(coordinates, fill_cell)
		coordinates += increment
		
	if count > 1:
		extend(direction, count-1, fill_cell)
	

func fill(content : Array[Cell], start_coordinate : Vector2i, increment : Vector2i):
	var coordinate = start_coordinate	
	for cell : Cell in content:
		collapse_cell(coordinate, cell, true)
		coordinate += increment	
	
