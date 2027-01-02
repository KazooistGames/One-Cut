
class_name Arbor extends StaticBody2D

const SPRITE_DIMENSIONS = Vector2(24, 24)

enum TrunkType {
	canopy = 0,
	trunk = 1,
	branch = 2,
	stump = 3
}

static var Trunk_Sprite : CompressedTexture2D = null :
	get():
		if Trunk_Sprite == null:
			Trunk_Sprite = load("res://Scenes/Foliage/Trunk_Segment/tree_1.png")
		return Trunk_Sprite


var all_trunk_segments : Dictionary[int, TrunkType] = {}
var rng : RandomNumberGenerator


func _ready() -> void:
	collision_layer = OneCut.LAYER.OBSTACLE
		
func generate(rng_seed : int) -> bool:
	rng = RandomNumberGenerator.new()
	rng.seed = rng_seed

	clear()
	
	# build trunk!
	var height = rng.randi_range(4, 8)
	for index in range(height):	
		var top : bool = index == (height - 1)
		var bottom : bool = index == 0
		var trunk_type : TrunkType	
		if top and bottom:
			trunk_type = TrunkType.canopy if rng.randf() > 0.5 else TrunkType.stump
		elif top:
			trunk_type = TrunkType.canopy
		elif bottom:
			trunk_type = TrunkType.stump	
		else:
			trunk_type = rng.randi_range(2, 2)
		all_trunk_segments[index] = trunk_type	
		
		
		
		_build_trunk()

	return true
	
func clear():
	for segment in all_trunk_segments.values():
		segment.queue_free()
	all_trunk_segments.clear()
	

func _build_trunk():
	for index : int in all_trunk_segments.keys():
		var trunk_type = all_trunk_segments[index]
		assert(trunk_type * SPRITE_DIMENSIONS.y < Trunk_Sprite.get_size().y)
		
		var trunk_sprite := Sprite2D.new()
		trunk_sprite.region_enabled = true
		trunk_sprite.texture = Trunk_Sprite
		
		var x = 0
		var y = SPRITE_DIMENSIONS.y * trunk_type
		var w = SPRITE_DIMENSIONS.x
		var h = SPRITE_DIMENSIONS.y
		trunk_sprite.region_rect = Rect2(x, y, w, h)
		trunk_sprite.flip_h = rng.randf() > 0.5
		
		var vertical_offset = -24 * all_trunk_segments.size()
		trunk_sprite.position = Vector2(0, vertical_offset)

		add_child(trunk_sprite)
		
