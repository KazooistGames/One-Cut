class_name Kazooist extends Node

static func unit_parabola(x:float, period:float):
		var scaled_x = (x-period) / period
		var y = -(pow(scaled_x, 2)) + 1
		return clampf(y, 0.0, 1.0)
	
	
static func assert_implemented(caller: Object) -> void:
	var script: Script = caller.get_script()
	var class_label: String = caller.get_class() # Fallback to built-in node type
	
	if script != null:
		# Godot 4.3+: gets the `class_name` of the child class directly
		var global_name := script.get_global_name()
		if not global_name.is_empty():
			class_label = global_name
		elif not script.resource_path.is_empty():
			class_label = script.resource_path.get_file().get_basename()
	
	# Index 0 is assert_implemented(); Index 1 is the abstract base method that called it
	var stack := get_stack()
	var func_name: String = stack[1]["function"] if stack.size() >= 2 else "unknown_func"
	
	var node_info: String = " (Node: '%s')" % caller.name if caller is Node else ""
	push_error("Unimplemented method: %s.%s()%s must be overridden." % [class_label, func_name, node_info])	
	
	
