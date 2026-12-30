class_name GameplayCamera extends Camera2D

'''
One handler for all camera work in the game.
Provides highly ergonomic, simplified tooling.
Allows for bumpless transfer between gameplay, cinematics, and UI.
'''

# TODO: look into using dynamic tweening

const OFFSET_SPEED_SCALAR := 2

const GAMEPLAY_RESOLUTION := Vector2i(480, 270)
const WINDOW_RESOLUTION := Vector2i(1920, 1080)

var target_position := Vector2.ZERO
var scroll_speeds := Vector2.ONE

@onready var x_deadband := Deadband.new(self, "global_position:x")
@onready var y_deadband := Deadband.new(self, "global_position:y")

func _ready():
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
	window.size = WINDOW_RESOLUTION	# Actual window size on screen
	window.content_scale_size = GAMEPLAY_RESOLUTION	# Internal resolution the game renders at
	add_child(x_deadband)
	add_child(y_deadband)
	
	
func _physics_process(delta: float) -> void:
	
	# Set standard increment before deadbanding and accounting for overshoot
	var target_offset: Vector2 = target_position - global_position
	var speed: Vector2 = scroll_speeds + abs(target_offset) * OFFSET_SPEED_SCALAR
	
	var increment: Vector2 = speed * target_offset.sign() * delta
	
	# X target-correction
	if is_instance_valid(x_deadband):
		pass
		x_deadband.zero = target_position.x
		if x_deadband.latch:
			increment.x = 0
		elif abs(increment.x) > abs(target_offset.x):
			increment.x = target_offset.x
			
	# Y target-correction
	if is_instance_valid(y_deadband):
		y_deadband.zero = target_position.y
		if y_deadband.latch:
			increment.y = 0
		elif abs(increment.y) > abs(target_offset.y):
			increment.y = target_offset.y
		
	# Final increment
	global_position += increment
	
	
	
	
	
