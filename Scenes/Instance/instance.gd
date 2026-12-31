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
static var requested : Instance = null

func _enter_tree() -> void:
	active = self
	print("activated instance: %s, %s" % [self, self.get_script().get_global_name()])
	activated.emit(active)

	
func _exit_tree() -> void:
	if active == self:
		print("de-activated instance: %s, %s" % [self, self.get_script().get_global_name()])
		deactivated.emit(self)
		active = null
	
	
func client_setup() -> void: 
	Kazooist.assert_implemented(self)
	
func server_build() -> void: 			# server only
	Kazooist.assert_implemented(self)
	

func on_player_ready(id: int) -> void: 		# server only
	var spawn : Vector2i = Vector2i(
		World.map.bounding_rect.get_center().x,
		World.map.bounding_rect.position.y)
	spawn -= Vector2i(0, 250)
	World.create_guy(id, spawn)
