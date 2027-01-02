@tool

extends StaticBody2D

const sprite_dimensions = Vector2(24, 24)

enum Section {
	canopy = 0,
	trunk = 1,
	branch = 2,
	stump = 3
}

@export var Section_Index = 0

@onready var sprite : Sprite2D = $Sprite2D
@onready var collider : CollisionShape2D = $CollisionShape2D

var vegetation = null
var rng : RandomNumberGenerator

func generate(index, rng_seed : int):
	rng = RandomNumberGenerator.new()
	rng.seed = rng_seed
	if vegetation:
		vegetation.queue_free()
	
	if index * sprite_dimensions.y >= $Sprite2D.texture.get_size().y:
		return false
		
	var x = 0
	var y = sprite_dimensions.y * index
	var w = sprite_dimensions.x
	var h = sprite_dimensions.y
	$Sprite2D.region_rect = Rect2(x, y, w, h)
	$Sprite2D.flip_h = randf() > 0.5
	
	if index == Section.canopy:
		$CollisionShape2D.disabled = rng.randf() > 0.5
		
	if index == Section.branch:
		var limb_prefab : PackedScene = load("res://Scenes/Foliage/Limb.tscn")
		vegetation = limb_prefab.instantiate()
		vegetation.Direction = -1 if $Sprite2D.flip_h else 1
		add_child(vegetation)
		var x_offset = -sprite_dimensions.x if $Sprite2D.flip_h else sprite_dimensions.x
		vegetation.position = Vector2(x_offset, 2)
	elif index == Section.canopy:
		var canopy_prefab : PackedScene = load("res://Scenes/Foliage/Bush/Bush.tscn")
		vegetation = canopy_prefab.instantiate()
		add_child(vegetation)
		var y_offset = -5
		vegetation.position = Vector2(0, y_offset)
	
	return true
	
