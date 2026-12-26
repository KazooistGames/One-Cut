class_name Hub extends Game

const MAP_SIZE := Vector2i(12, 5)

@onready var home_guy : Guy = $Swordsman
@onready var home_harness : PlayerHarness = $PlayerHarness

func _ready():
	map.built.connect(setup_guy)
	map.builder_function = _home_builder


func setup_guy():
	@warning_ignore("integer_division")
	home_guy.position = MAP_SIZE * Cell.SIZE / 2 * Vector2i(1, -1)
	LocalInterface.harness = home_harness


func _home_builder(map : Map):
	map.root_chunk = map.chunk_spawn(Vector2i.ZERO,  MAP_SIZE)	
	
	map.root_chunk.generate(map.rng.randi())
	await map.root_chunk.generated
	
	#guarantee dirt at bottom
	var ground_array : Array[Cell] = []
	ground_array.resize(MAP_SIZE.x)
	ground_array.fill(Cell.Ground_Templates.pick_random())
	map.root_chunk.fill(ground_array, MAP_SIZE - Vector2i.ONE, Vector2i.LEFT)
	
	#guarantee sky at top
	var sky_array : Array[Cell] = []
	sky_array.resize(MAP_SIZE.x)
	sky_array.fill(Cell.Sky_Templates.pick_random())
	map.root_chunk.fill(sky_array, Vector2i.ZERO, Vector2i.RIGHT)
	



	
