
class_name Treee extends Node2D

const bottom_section_index := 3
const limb_section_index := 1
const top_section_index := 0

static var trunk_segment_prefab : Resource = null :
	get():
		if trunk_segment_prefab == null:
			trunk_segment_prefab = load("res://Scenes/Foliage/Trunk_Segment/Trunk_Segment.tscn")
		return trunk_segment_prefab


var trunk_segments : Array[StaticBody2D] = []
var rng : RandomNumberGenerator

		
func generate(rng_seed : int) -> bool:
	rng = RandomNumberGenerator.new()
	rng.seed = rng_seed
	
	var height = rng.randi_range(4, 8)
	for segment in trunk_segments:
		segment.queue_free()
		
	trunk_segments.clear()
	trunk_segment_prefab 
	for index in range(height):	
		var top : bool = index == (height - 1)
		var bottom : bool = index == 0
		var section_index : int	
		if top and bottom:
			section_index = top_section_index if rng.randf() > 0.5 else bottom_section_index
		elif top:
			section_index = top_section_index
		elif bottom:
			section_index = bottom_section_index	
		else:
			section_index = rng.randi_range(2, 2)
		
		var new_segment : StaticBody2D = trunk_segment_prefab.instantiate()
		add_child(new_segment)	
		new_segment.Section_Index = section_index

		var vertical_offset = -24 * trunk_segments.size()
		new_segment.position = Vector2(0, vertical_offset)
		trunk_segments.append(new_segment)	
	
	return true
	
