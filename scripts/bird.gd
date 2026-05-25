extends Node2D
## Pterodactyl — animated wings from spritesheet

var wing_frame: int = 0
var wing_timer: float = 0.0
var passed: bool = false

# PTERODACTYL {x:134, y:2} with two 46×40 frames side by side
const BIRD_X: int = 134
const BIRD_Y: int = 2
const BIRD_W: int = 46
const BIRD_H: int = 40

func _ready() -> void:
	queue_redraw()
	Global.night_changed.connect(_on_night)

func _on_night(_night: bool) -> void:
	queue_redraw()

func _process(delta: float) -> void:
	if not Global.game_started or Global.is_game_over:
		return
	wing_timer += delta
	if wing_timer > 0.2:
		wing_timer = 0.0
		wing_frame = (wing_frame + 1) % 2
		queue_redraw()
	if not passed and position.x < 60:
		passed = true
		Global.add_score(1)

func get_collision_rect() -> Rect2:
	# Full sprite height + 6px buffer to ensure overlap with dino at all fly heights
	return Rect2(position.x - BIRD_W / 2.0 + 6, position.y - BIRD_H, BIRD_W - 12, BIRD_H + 6)

func _draw() -> void:
	var tex: Texture2D = preload("res://assets/sprites/offline-sprite.png")
	var src_x: int = BIRD_X + wing_frame * BIRD_W
	var src := Rect2i(src_x, BIRD_Y, BIRD_W, BIRD_H)
	draw_texture_rect_region(tex, Rect2(-BIRD_W/2.0, -BIRD_H, BIRD_W, BIRD_H), src)
