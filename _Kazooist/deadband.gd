class_name Deadband extends Node


signal latched
signal unlatched

signal breached


var latch := true

var node: Node
var property: String

var zero: float= 0.0
var span: float= 1.0 :
	set(value):
		span = abs(value)

var latch_delay: float= 1.0 :
	set(value):
		latch_delay = abs(value)
var unlatch_delay: float= 1.0 :
	set(value):
		unlatch_delay = abs(value)


var latch_timer: float= 0.0 :
	get:
		return latch_timer
var unlatch_timer: float= 0.0 :
	get:
		return unlatch_timer

var actual: float = 0.0 :
	get():
		return actual
		

func _init(my_node, my_property, my_zero:=0.0, my_span:=0.0, my_latch_delay:=0.0, my_unlatch_delay:=0.0):
	node = my_node
	if not is_instance_valid(node):
		push_error("Invalid node instance: %s. Freeing deadband_resource" % my_node)
		return
	property = my_property
	actual = node.get_indexed(property)
	if not actual is float:
		push_error("Invalid property '%s' on node %s" % [property, node])
		return
	zero = my_zero
	span = abs(my_span)
	latch_delay = abs(my_latch_delay)
	unlatch_delay = abs(my_unlatch_delay)

	return


func _physics_process(delta: float) -> void:
	if not is_instance_valid(node):
		push_error("Invalid node instance: %s. Freeing deadband resource." % node)
		queue_free()
		return
		
	actual = float(node.get_indexed(property))
	var offset := actual - zero
	
	if is_equal_approx(actual, zero):
		unlatch_timer = 0.0
		latch_timer += delta
		if latch_timer >= latch_delay: # seal-in the latch
			latch = true
			latch_timer = 0.0
			latched.emit()
	elif abs(offset) > span: # deadband breached; immediately unlatch
		latch = false
		latch_timer = 0.0
		unlatch_timer = 0.0
		breached.emit()
		unlatched.emit()
		print("breach")
	else: # unlatch after delay for eventual consistency
		latch_timer = 0.0
		unlatch_timer += delta
		if unlatch_timer >= unlatch_delay:
			latch = false
			unlatched.emit()
			
	#if latch:
		## Currently locked: only break out once we reach or exceed span
		#if abs(offset) > span:
			#print(unlatch_timer)
			#unlatch_timer += delta
			#if unlatch_timer >= unlatch_delay:
				#latch = false
				#unlatched.emit()
		#else:
			#unlatch_timer = 0.0
	#else:
		## Currently tracking: stay unlatched until we return all the way to zero
		#if is_equal_approx(actual, zero):
			#latch_timer += delta
			#if latch_timer >= latch_delay:
				#latch_timer = 0.0
				#latch = true
				#latched.emit()
		#else:
			#latch_timer = 0.0
