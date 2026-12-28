class_name GameplayCamera extends Camera2D

const BASE_X_SCROLL_SPEED := 0.25
const BASE_SCROLL_SPEED := 0.25
const DEADBAND := (Guy.JUMP_BASE_HEIGHT * 3) + 1
const DEADBAND_TIMEOUT := 3

const GAMEPLARESOLUTION := Vector2i(480, 270)
const WINDOW_RESOLUTION := Vector2i(1920, 1080)

@export var target_position := Vector2(0, 0)

@onready var hud = $HUD
@onready var poise_meter : ColorRect = $HUD/poise_meter
@onready var fov_light : PointLight2D = $PointLight2D

var target_guy : Guy = null :
	get():
		return target_guy
	set(value):
		if value == null:
			hud.visible = false
		else:
			hud.visible = true
		target_guy = value

var fixed := false
var fixed_spot := Vector2i(0, 0)

var deadbanded := false
var deadband_timer := 0.0
var deadbanding_enabled := false

func _ready():
	hud.visible = false
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
	window.size = WINDOW_RESOLUTION	# Actual window size on screen
	window.content_scale_size = GAMEPLARESOLUTION	# Internal resolution the game renders at
	

func _process(delta : float) -> void:
	if target_guy != null:
		fov_light.global_position = target_guy.global_position
		_update_bush_transparency()
		_update_guhidden()	
		_update_hud(delta)
	
	
func _physics_process(delta: float) -> void:
	if fixed:
		target_position = fixed_spot
		deadbanded = false
	elif target_guy != null:
		target_position = target_guy.global_position

	# Scroll x
	var x_offset = abs(target_position.x - global_position.x)
	var x_speed = BASE_X_SCROLL_SPEED + x_offset / 20.0
	
	# Scroll y
	var y_offset : float = abs(target_position.y - global_position.y)
	var y_speed = BASE_SCROLL_SPEED + y_offset/25.0
	
	if not deadbanding_enabled:
		deadbanded = false
	elif y_offset >= DEADBAND:
		deadbanded = false
	elif y_offset <= 0.01:
		deadband_timer = 0.0
		deadbanded = true
	else:
		deadband_timer += delta

	global_position.x = move_toward(global_position.x, target_position.x, x_speed)	
	if not deadbanded:
		global_position.y = move_toward(global_position.y, target_position.y, y_speed)
	

func _update_hud(_delta):
	assert(target_guy != null)
	poise_meter.size.x = target_guy.Poise * 100
	
	
func _update_bush_transparency():
	assert(target_guy != null)
	var bushes : Array[Node] = get_tree().get_nodes_in_group("Bush")
	for bush in bushes:
		bush.Transparent = bush.inhabitants.has(target_guy)


func _update_guhidden():
	assert(target_guy != null)
	var guys : Array[Node] = get_tree().get_nodes_in_group("Guy")
	for guy in guys:
		if guy == guy:
			pass
		else:
			guy.sprite.visible = can_see_through_all_concealments(guy)
		
		
func can_see_through_all_concealments(other_guy : CharacterBody2D) -> bool:
	for concealment in other_guy.Concealments:
		if concealment == null:
			continue
		elif not target_guy.Concealments.has(concealment):
			return false
	return true
	
	
