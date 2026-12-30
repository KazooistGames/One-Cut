class_name PlayerHarness extends Node

'''
Holds player action business logic routing.
Abstracts state from the way it is generated.
Asserts peer-to-peer input authority decisions.
'''
#TODO: add synchronizer awareness

enum Action {
	left  = 1 << 0,
	right = 1 << 1,
	up    = 1 << 2,
	down  = 1 << 3,
	interact   = 1 << 4,
	smash      = 1 << 5,
}

@export var held_mask: int = 0 	
@export var press_seq: int = 0
@export var path_to_guy: String:
	get:
		if is_instance_valid(guy) and is_inside_tree() and guy.is_inside_tree():
			return String(get_path_to(guy))
		return ""
	set(value):
		if value.is_empty():
			guy = null
		else:
			guy = get_node_or_null(value)

var guy : Guy

var _prev_held_mask: int = 0
var _seen_press_seq: int = 0

var just_pressed_mask: int = 0
var just_released_mask: int = 0

@onready var synchronizer : MultiplayerSynchronizer = $MultiplayerSynchronizer

func _physics_process(_delta: float) -> void:
	var guy = get_node_or_null(path_to_guy)
	if guy:
		# Detect edges across all buttons at once
		just_pressed_mask = held_mask & ~_prev_held_mask
		just_released_mask = ~held_mask & _prev_held_mask
		# Catch ultra-fast taps where held_mask returned to 0 before this tick
		if press_seq != _seen_press_seq and just_pressed_mask == 0:
			# TODO: trigger ultra-fast taps here by sending last_pressed_mask
			pass

		_prev_held_mask = held_mask
		_seen_press_seq = press_seq

		# INTERACT (Edge)
		if just_pressed_mask & Action.interact:
			guy.interact()

		# MOVEMENT (Held State)
		var left := bool(held_mask & Action.left)
		var right := bool(held_mask & Action.right)
		guy.left_right = int(right) - int(left)
		guy.jump_latch = bool(held_mask & Action.up)

		if held_mask & Action.down:
			guy.duck()
		else:
			guy.release_duck()

		# ATTACK (Edges)
		if just_pressed_mask & Action.smash:
			guy.charge()
		elif just_released_mask & Action.smash:
			guy.release()
