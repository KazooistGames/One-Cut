class_name Game extends Node

var map : Map

## Guys assigned mapped by ID (typically player/peer_id)
var characters : Dictionary[int, Guy] = {}

@onready var character_spawner : MultiplayerSpawner = $MultiplayerSpawner
@onready var character_prefab := preload("res://Scenes/Guy/Archetypes/Swordsman/Swordsman.tscn")


func spawn_character(data):
	#TODO: create business logic for gamemode spawning
	var character_id = data['character_id']
	var new_character = character_prefab.instantiate()
	new_character.name = "Guy_%s" % character_id
	new_character.position = map.get_spawn_point()
	characters[character_id] = new_character
	print("%s: spawned %s" % [multiplayer.get_unique_id(), character_id])
	return new_character
	
	
func despawn_character(character_id : int):
	var guy : Guy = characters[character_id]
	if guy:
		guy.queue_free()
		
func play(seed : int):
	map.build(seed)
