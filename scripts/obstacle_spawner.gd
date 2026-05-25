extends Node2D
## Spawns cactus and pterodactyl obstacles

var spawn_timer: float = 0.0
var next_spawn: float = 2.0
var obstacles: Array[Node2D] = []

const OBSTACLE_TSN := preload("res://scenes/obstacle.tscn")
const BIRD_TSN := preload("res://scenes/bird.tscn")

func _ready() -> void:
	reset()

func _process(delta: float) -> void:
	if not Global.game_started or Global.is_game_over:
		return
	
	spawn_timer += delta
	if spawn_timer >= next_spawn:
		spawn_timer = 0.0
		spawn()
		next_spawn = randf_range(max(0.6, 2.0 / (Global.game_speed / 400.0)), max(1.2, 3.5 / (Global.game_speed / 400.0)))
	
	# Move obstacles
	for obs in obstacles:
		obs.position.x -= Global.game_speed * delta
	
	# Remove off-screen
	var remove: Array[Node2D] = []
	for obs in obstacles:
		if obs.position.x < -200:
			remove.append(obs)
	for obs in remove:
		obstacles.erase(obs)
		obs.queue_free()

func spawn() -> void:
	var speed_factor: float = Global.game_speed / 400.0
	var can_bird: bool = Global.score > 400 and speed_factor > 1.3
	var spawn_bird: bool = can_bird and randf() < 0.35
	
	var obs: Node2D
	if spawn_bird:
		obs = BIRD_TSN.instantiate()
		obs.position.y = 380.0 - [40.0, 70.0, 100.0][randi() % 3]  # fly heights above ground
	else:
		obs = OBSTACLE_TSN.instantiate()
		obs.cactus_type = randi() % 6
		obs.position.y = 380.0  # ground level
	
	obs.position.x = 1200.0
	add_child(obs)
	obstacles.append(obs)

func clear_all() -> void:
	for obs in obstacles:
		if is_instance_valid(obs):
			obs.queue_free()
	obstacles.clear()
	reset()

func reset() -> void:
	spawn_timer = 0.0
	next_spawn = 1.2
