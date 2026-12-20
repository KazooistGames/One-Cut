@tool
class_name FrameRig
extends Sprite2D

@export var playing := false :
	set(value):
		playing = value
		if sheet == null:
			return
		elif playing and current_frame_index == sheet.last_i:
			current_frame_index = sheet.first_i
			
@export var playback_speed = 1.0
@export var current_frame_index := 0
@export var frame_timer := 0.0
@export var editor_frame := -1


@export var sheet : FrameSheet :
	get:
		return sheet
	set(value):
		sheet = value	
		if sheet != null:
			frame_timer = 0
			equalize_box_colliders(sheet.hurt_frames, hurtbox)
			equalize_box_colliders(sheet.hit_frames, hitbox)
			equalize_box_colliders(sheet.physics_frames, get_parent())
			play()		

signal started()
signal looped()
signal finished()
	
@onready var hitbox : HitBox = $hitBox
@onready var hurtbox : HurtBox = $hurtBox
@onready var guy : Guy = get_parent()

func _ready() -> void:
	sheet = $ready #guarantees it isnt null on load..

func _physics_process(delta: float) -> void:
	if sheet == null:
		return
		
	if Engine.is_editor_hint() and editor_frame >= 0:
		current_frame_index = editor_frame + sheet.first_i
	elif not playing:
		frame_timer = 0
	else:
		frame_timer += delta * playback_speed
		var frame_period : float = 1.0 / sheet.fps
		if frame_timer >= frame_period:
			frame_timer -= frame_period
			_get_next_frame()		

	current_frame_index = clampi(current_frame_index, sheet.first_i, sheet.last_i)
	_render_current_frame()
	_simulate_current_frame(get_parent(), sheet.physics_frames)
	if hurtbox != null:
		_simulate_current_frame(hurtbox, sheet.hurt_frames)
	if hitbox != null:
		_simulate_current_frame(hitbox, sheet.hit_frames)


func _get_next_frame():
	if current_frame_index < sheet.last_i:
		current_frame_index += 1	
	elif sheet.loop or Engine.is_editor_hint():
		current_frame_index = sheet.first_i
		looped.emit()	
	else:
		stop()


func _render_current_frame():
	if sheet.texture != null:	#get exact frame texture based on active state and offset coordinates
		texture = sheet.texture
		var x = sheet.tex_size.x * current_frame_index
		var y = 0
		var w = sheet.tex_size.x
		var h = sheet.tex_size.y
		region_rect = Rect2(x, y, w, h)


func _simulate_current_frame(container : Node2D, box_sheets : Array[BoxSheet]):
	var active_frame_index = current_frame_index - sheet.first_i
	assert(container != null)
	var colliders = container.get_children().filter(func(x : Node): return x is CollisionShape2D and not x.is_queued_for_deletion())
	assert(colliders.size() == box_sheets.size())
	for index in range(min(colliders.size(), box_sheets.size())): # just a little robustness to prevent us from ever getting and index issue
		var box_sheet : BoxSheet = box_sheets[index]
		var collider : CollisionShape2D = colliders[index]
		set_collider_frame(collider, box_sheet, active_frame_index)
		
		
func play():
	started.emit()
	texture = sheet.texture
	current_frame_index = sheet.first_i
	playing = true
	
func stop():
	finished.emit()
	playing = false
	
	
func set_state(state_name : String):
	if sheet == null:
		pass
	elif state_name == sheet.name:
		return
		
	var children = get_children()
	for child in children:
		if not child is FrameSheet:
			pass
		elif child.name == state_name:
			sheet = child
			break
	
	
func equalize_box_colliders(box_frames : Array[BoxSheet], container : Node2D):
	if container == null:
		return
	var colliders : Array[CollisionShape2D]
	colliders.assign(container.get_children().filter(func(x): return x is CollisionShape2D))
	while(colliders.size() < box_frames.size()):
		var new_col = CollisionShape2D.new()
		new_col.shape = CapsuleShape2D.new()
		colliders.append(new_col)
		container.add_child.call_deferred(new_col)
	while(colliders.size() > box_frames.size()):	
		colliders.pop_back().queue_free()
	assert(colliders.size() == box_frames.size())
	for i in range(box_frames.size()):
		if box_frames[i].type == BoxSheet.Type.hurt:
			colliders[i].debug_color = Color.SKY_BLUE
		elif box_frames[i].type == BoxSheet.Type.hit:
			colliders[i].debug_color = Color.RED
		elif box_frames[i].type == BoxSheet.Type.physics:
			colliders[i].debug_color = Color.GREEN
		colliders[i].debug_color.a = 0.3

			
func set_collider_frame(collider : CollisionShape2D, frames : BoxSheet, active_frame_index : int):
	# uses ternaries as null coalescion to avoid editor error spam
	var frame_offset = frames.offset[active_frame_index] if active_frame_index >= 0 and active_frame_index < frames.offset.size() else null
	var frame_radius = frames.radius[active_frame_index] if active_frame_index >= 0 and active_frame_index < frames.radius.size() else null
	var frame_height = frames.height[active_frame_index] if active_frame_index >= 0 and active_frame_index < frames.height.size() else null
	var frame_rotation = frames.rotation[active_frame_index] if active_frame_index >= 0 and active_frame_index < frames.rotation.size() else null
	
	if frame_offset != null:
		frame_offset.x *= -guy.facing_direction 
		collider.position = frame_offset
	if frame_radius != null:
		collider.shape.radius = frame_radius
	if frame_height != null:
		collider.shape.height = frame_height	
	if frame_rotation != null:
		collider.rotation_degrees = frame_rotation
