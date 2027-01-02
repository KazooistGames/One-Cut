class_name MapPainter extends Node


## Sever-level painter with ergonomic functions
func paint(map: Map, coords : Vector2i, cells : Dictionary[Vector2i, Cell]):
	#assert(multiplayer.is_server())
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
func apply_paint(map : Map, coords : Vector2i, data : Dictionary):
	map.edits.get_or_add(coords, {}).merge(data, true)
	if map.all_chunks.has(coords):
		apply_edits(map, coords)

## Used by RPCs and MultiplayerSpawners to assert hand-carved content into chunks
func apply_edits(map:Map, coords : Vector2i):
	for cell_coord in map.edits.get(coords, {}):
		var cell_value := Cell.Default_Templates[map.edits[coords][cell_coord]]
		map.all_chunks[coords].set_cell(cell_coord, cell_value)
