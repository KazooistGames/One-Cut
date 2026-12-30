class_name Tile extends Node2D

static var PrefabPolygons : Dictionary = {}

static var PrefabForegrounds : Dictionary[String, CompressedTexture2D] = {} :
	get():
		if PrefabForegrounds == {}:
			PrefabForegrounds = get_all_Prefabs("res://Scenes/Map/Tile/foreground/")
		return PrefabForegrounds
		
static var PrefabBackgrounds : Dictionary[String, CompressedTexture2D] = {} :
	get():
		if PrefabBackgrounds == {}:
			PrefabBackgrounds = get_all_Prefabs("res://Scenes/Map/Tile/background/")
		return PrefabBackgrounds

static func get_all_Prefabs(path: String) -> Dictionary[String, CompressedTexture2D]:
	assert(DirAccess.dir_exists_absolute(path), "Path does not exist: " + path)
	var results : Dictionary[String, CompressedTexture2D] = {}
	var files = DirAccess.get_files_at(path)
	
	for file in files:
		# Skip Godot import files and only process recognized image extensions
		if file.ends_with(".import"):
			continue
			
		var ext = file.get_extension().to_lower()
		if ext in ["png", "jpg", "jpeg", "svg", "webp", "tga"]:
			# Combine the base path with the filename to get the absolute path
			var full_path = path.path_join(file)
			var texture = load(full_path)
			
			if texture is CompressedTexture2D:
				results[file.get_basename()] = texture
				
	return results

var signature = ''
var body : StaticBody2D
var foreground : Sprite2D
var background : Sprite2D


func apply(chunk : Chunk, top_left_coord : Vector2i):
	signature = ''
	signature += _correlate_cell_code(chunk, top_left_coord)
	signature += _correlate_cell_code(chunk, top_left_coord + Vector2i.RIGHT)
	signature += _correlate_cell_code(chunk, top_left_coord + Vector2i.DOWN)
	signature += _correlate_cell_code(chunk, top_left_coord + Vector2i.RIGHT + Vector2i.DOWN)
	
	# build background
	if not PrefabBackgrounds.has(signature):
		push_error("missing signature for background: " + signature)
		return
	background = Sprite2D.new()
	add_child(background)
	background.texture = PrefabBackgrounds[signature]
	
	# build foreground
	if not PrefabForegrounds.has(signature):
		push_error("missing signature for foreground: " + signature)
		return
	foreground = Sprite2D.new()
	add_child(foreground)
	foreground.texture = PrefabForegrounds[signature]
	var polys : Array[PackedVector2Array]
	if PrefabPolygons.has(signature):
		polys = (PrefabPolygons[signature] as Array[PackedVector2Array]).duplicate()
	else:	
		var image := foreground.texture.get_image()
		var bitmap: BitMap = BitMap.new()
		bitmap.create_from_image_alpha(image)
		# Convert the bitmap into an array of polygons
		polys = bitmap.opaque_to_polygons(Rect2(Vector2.ZERO, image.get_size()), 2.0)
		PrefabPolygons[signature] = polys
		
	# Create CollisionPolygon2D nodes for each generated polygon
	body = StaticBody2D.new()
	body.collision_layer = OneCut.LAYER.TERRAIN
	body.collision_mask = OneCut.LAYER.GUY
	add_child(body)
	#var half := Vector2(foreground.texture.get_size()) / 2.0
	for poly in polys:
		var collision_polygon = CollisionPolygon2D.new()
		collision_polygon.build_mode = CollisionPolygon2D.BUILD_SOLIDS 
		collision_polygon.polygon = poly
		body.add_child(collision_polygon)
		collision_polygon.set_owner(self)
		collision_polygon.position -= Vector2(foreground.texture.get_image().get_size() / 2.0)
	position = (top_left_coord * Cell.SIZE) + Cell.SIZE
	
	
func _correlate_cell_code(chunk : Chunk, coord : Vector2i) -> String:
	#TODO: keep an eye on this, its a contrived link and bad architecture
	var cell : Cell = World.map.get_cell(chunk, coord)
	if is_instance_valid(cell):
		match cell.Tag:
			Cell.Biomes.sky:
				return 's'
			Cell.Biomes.underground:
				return 'c'
			Cell.Biomes.ground:
				return 'd'
	else:
		return '_'
	return '*'


func toggle_visibility():
	if foreground.visible and background.visible:
		background.visible = false
	elif foreground.visible and not background.visible:
		background.visible = true
		foreground.visible = false
	elif not foreground.visible and background.visible:
		background.visible = false
	else:
		background.visible = true
		foreground.visible = true
