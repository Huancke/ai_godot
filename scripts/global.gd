extends Node
## Global autoload — game state, score, speed, day/night, high score persistence

var score: int = 0
var high_score: int = 0
var game_speed: float = 400.0
var max_speed: float = 1000.0
var speed_increment: float = 8.0
var is_game_over: bool = false
var is_night: bool = false
var night_threshold: int = 700
var night_toggle: int = 700
var game_started: bool = false

signal score_changed(score: int)
signal speed_changed(speed: float)
signal game_over
signal night_changed(night: bool)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_high_score()

func _process(delta: float) -> void:
	if not game_started or is_game_over:
		return
	game_speed = min(game_speed + speed_increment * delta, max_speed)
	speed_changed.emit(game_speed)

func add_score(amount: int = 1) -> void:
	score += amount
	score_changed.emit(score)
	if score >= night_threshold:
		night_threshold += night_toggle
		is_night = not is_night
		night_changed.emit(is_night)

func start_game() -> void:
	score = 0
	game_speed = 400.0
	is_game_over = false
	game_started = true
	night_threshold = night_toggle
	is_night = false
	night_changed.emit(false)

func end_game() -> void:
	is_game_over = true
	game_started = false
	if score > high_score:
		high_score = score
		save_high_score()
	game_over.emit()

func load_high_score() -> void:
	var f := FileAccess.open("user://highscore.save", FileAccess.READ)
	if f:
		high_score = f.get_32()
		f.close()

func save_high_score() -> void:
	var f := FileAccess.open("user://highscore.save", FileAccess.WRITE)
	if f:
		f.store_32(high_score)
		f.close()
