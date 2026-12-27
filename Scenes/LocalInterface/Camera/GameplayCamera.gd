class_name GameplayCamera extends Camera2D

const BASE_X_SCROLL_SPEED := 0.25
const BASE_Y_SCROLL_SPEED := 0.25
const Y_DEADBAND := (Guy.JUMP_BASE_HEIGHT * 3) + 1
const DEADBAND_PERIOD := 3

const GAMEPLAY_RESOLUTION := Vector2i(480, 270)
const WINDOW_RESOLUTION := Vector2i(1920, 1080)

@export var target_position := Vector2(0, 0)

@onready var hud = $HUD
@onready var poise_meter : ColorRect = $HUD/poise_meter
@onready var fov_light : PointLight2D = $PointLight2D

var x_target := 0.0
var y_target := 0.0
var y_offset := -6.0
var y_deadbanded := false
var y_deadband_timer := 0.0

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

func _ready():
	hud.visible = false
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
	
	window.size = WINDOW_RESOLUTION	# Actual window size on screen
	window.content_scale_size = GAMEPLAY_RESOLUTION	# Internal resolution the game renders at
	

func _process(delta : float) -> void:
	if target_guy != null:
		target_position = target_guy.global_position
		fov_light.global_position = target_guy.global_position
		_update_bush_transparency()
		_update_guy_hidden()	
		_update_hud(delta)
	
	
func _physics_process(delta: float) -> void:
	if fixed:
		global_position = fixed_spot
	elif target_guy != null:
		track_guy_horizontally(delta)
		track_guy_vertically(delta)

	
func track_guy_horizontally(_delta):
	assert(target_guy != null)
	x_target = target_guy.global_position.x
	var offset_from_target : float = abs(x_target - global_position.x)
	var speed = BASE_X_SCROLL_SPEED + offset_from_target / 20.0
	global_position.x = move_toward(global_position.x, target_position.x, speed)


func track_guy_vertically(delta):
	assert(target_guy != null)
	var offset_from_target : float = abs(y_target - global_position.y)
	if y_deadband_timer >= DEADBAND_PERIOD:
		y_deadbanded = false
		y_deadband_timer = 0.0
	elif y_deadbanded:
		y_target = target_guy.global_position.y + y_offset
	else:
		var speed = BASE_Y_SCROLL_SPEED + offset_from_target/25.0
		global_position.y = move_toward(global_position.y, y_target, speed)
		if abs(y_target - target_guy.global_position.y) >= Y_DEADBAND:
			y_target = target_guy.global_position.y + y_offset
			
	if offset_from_target >= Y_DEADBAND:
		y_deadbanded = false
	elif offset_from_target <= 0.01:
		y_deadband_timer = 0.0
		y_deadbanded = true
	else:
		y_deadband_timer += delta


func _update_hud(_delta):
	assert(target_guy != null)
	poise_meter.size.x = target_guy.Poise * 100
	
	
func _update_bush_transparency():
	assert(target_guy != null)
	var bushes : Array[Node] = get_tree().get_nodes_in_group("Bush")
	for bush in bushes:
		bush.Transparent = bush.inhabitants.has(target_guy)


func _update_guy_hidden():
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
	
	
# TODO: finish cannibalizing this business logic into OneCut
func assert_render_resolution():
	var active_scene = OneCut.active_scene
	
	#if OneCut.at_title(): # render for title screen
		#get_window().content_scale_size = GAMEPLAY_RESOLUTION
		#position = Vector2i.ZERO
		#LocalInterface.camera.fixed = false
		#LocalInterface.toggle_menu(false)	
			
	#elif OneCut.is_home():
		## fixed camera that renders exactly the entire hub
		#var true_map_size = active_scene.map.root_chunk.actual_size * Cell.SIZE
		#get_window().content_scale_size = true_map_size
		#fixed_spot = true_map_size / 2
		#fixed = true
		#LocalInterface.toggle_menu(false)
		
	if OneCut.is_playing(): # playing
		get_window().content_scale_size = GAMEPLAY_RESOLUTION
		LocalInterface.camera.fixed = false
		LocalInterface.toggle_menu(false)
