extends Node2D
## Cactus obstacle — drawn from spritesheet

var cactus_type: int = 0
var passed: bool = false

const SMALL_X: int = 228; const SMALL_Y: int = 2; const SMALL_W: int = 17; const SMALL_H: int = 35
const LARGE_X: int = 332; const LARGE_Y: int = 2; const LARGE_W: int = 25; const LARGE_H: int = 50

func _ready() -> void:
	# Must queue redraw or _draw() never runs
	queue_redraw()
	Global.night_changed.connect(_on_night)

func _on_night(_night: bool) -> void:
	queue_redraw()

func _process(_delta: float) -> void:
	if not passed and position.x < 60:
		passed = true
		Global.add_score(1)

func get_collision_rect() -> Rect2:
	match cactus_type:
		0, 1, 2: return Rect2(position.x - SMALL_W / 2.0, position.y - SMALL_H, SMALL_W, SMALL_H)
		_: return Rect2(position.x - LARGE_W / 2.0, position.y - LARGE_H, LARGE_W, LARGE_H)

func _draw() -> void:
	var tex: Texture2D = preload("res://assets/sprites/offline-sprite.png")
	match cactus_type:
		0:
			draw_texture_rect_region(tex, Rect2(-SMALL_W/2.0, -SMALL_H, SMALL_W, SMALL_H), Rect2i(SMALL_X, SMALL_Y, SMALL_W, SMALL_H))
		1:
			draw_texture_rect_region(tex, Rect2(-SMALL_W/2.0, -SMALL_H, SMALL_W, SMALL_H), Rect2i(SMALL_X + SMALL_W + 1, SMALL_Y, SMALL_W, SMALL_H))
		2:
			draw_texture_rect_region(tex, Rect2(-LARGE_W/2.0, -LARGE_H, LARGE_W, LARGE_H), Rect2i(LARGE_X, LARGE_Y, LARGE_W, LARGE_H))
		3:
			draw_texture_rect_region(tex, Rect2(-LARGE_W/2.0, -LARGE_H, LARGE_W, LARGE_H), Rect2i(LARGE_X + LARGE_W + 1, LARGE_Y, LARGE_W, LARGE_H))
		4:
			draw_texture_rect_region(tex, Rect2(-SMALL_W/2.0 - 8, -SMALL_H, SMALL_W, SMALL_H), Rect2i(SMALL_X, SMALL_Y, SMALL_W, SMALL_H))
			draw_texture_rect_region(tex, Rect2(LARGE_W/2.0 - 4, -LARGE_H, LARGE_W, LARGE_H), Rect2i(LARGE_X, LARGE_Y, LARGE_W, LARGE_H))
		5:
			draw_texture_rect_region(tex, Rect2(-SMALL_W - 2, -SMALL_H, SMALL_W, SMALL_H), Rect2i(SMALL_X, SMALL_Y, SMALL_W, SMALL_H))
			draw_texture_rect_region(tex, Rect2(3, -SMALL_H + 6, SMALL_W, SMALL_H), Rect2i(SMALL_X + SMALL_W + 1, SMALL_Y, SMALL_W, SMALL_H))
