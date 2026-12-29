class_name Instance extends Node

'''
Gameplay loop business-logic agent abstract class.

Encapsulates discrete game logic to create a cohesive experience.
Singleton per scene tree.

Instantiation is activation.
'''


signal activated(node : Instance)
signal deactivated(node : Instance)

static var active : Instance = null


func _enter_tree() -> void:
	if not is_instance_valid(active):
		pass
	elif active != self:
		active.get_parent().remove_child(active)
		
	active = self
	print("activated instance: %s, %s" % [self, self.get_script().get_global_name()])
	activated.emit(active)

	
func _exit_tree() -> void:
	if active == self:
		print("de-activated instance: %s, %s" % [self, self.get_script().get_global_name()])
		deactivated.emit(self)
		active = null
	
