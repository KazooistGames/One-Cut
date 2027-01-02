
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


var trunk_segments : Dictionary[TrunkType, Sprite2D] = {}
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

		_extend_trunk(trunk_type)


	
	return true
	
func clear():
	for segment in trunk_segments.values():
		segment.queue_free()
	trunk_segments.clear()
	

func _extend_trunk(trunk_type : TrunkType):
	assert(trunk_type * SPRITE_DIMENSIONS.y < Trunk_Sprite.get_size().y)
	
	var new_trunk_segment := Sprite2D.new()
	new_trunk_segment.region_enabled = true
	new_trunk_segment.texture = Trunk_Sprite
	
	var x = 0
	var y = SPRITE_DIMENSIONS.y * trunk_type
	var w = SPRITE_DIMENSIONS.x
	var h = SPRITE_DIMENSIONS.y
	new_trunk_segment.region_rect = Rect2(x, y, w, h)
	new_trunk_segment.flip_h = rng.randf() > 0.5
	
	var vertical_offset = -24 * trunk_segments.size()
	new_trunk_segment.position = Vector2(0, vertical_offset)
	trunk_segments[trunk_type] = new_trunk_segment	
	add_child(new_trunk_segment)
	
