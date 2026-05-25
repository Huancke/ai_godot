extends Node2D
## Background clouds — hand-drawn with outline + fill for visibility

var clouds: Array[Dictionary] = []

const CLOUD_W: float = 80.0
const CLOUD_H: float = 28.0
const FILL_COLOR := Color(0.78, 0.78, 0.78, 0.85)
const LINE_COLOR := Color(0.45, 0.45, 0.45, 0.7)

func _ready() -> void:
	generate_clouds()

func generate_clouds() -> void:
	clouds.clear()
	var vw: float = get_viewport_rect().size.x
	for i in range(8):
		clouds.append({
			"x": randf() * vw,
			"y": randf_range(20, 160),
			"speed": randf_range(0.04, 0.12)
		})

func _process(delta: float) -> void:
	if not Global.game_started or Global.is_game_over:
		queue_redraw()
		return
	var vw: float = get_viewport_rect().size.x
	for c in clouds:
		c["x"] -= Global.game_speed * c["speed"] * delta
		if c["x"] < -CLOUD_W - 10:
			c["x"] = vw + randf() * 120
			c["y"] = randf_range(20, 160)
	queue_redraw()

func _draw() -> void:
	for c in clouds:
		var x: float = c["x"]
		var y: float = c["y"]
		var w: float = CLOUD_W * (0.85 + c.get("speed", 0.08) * 2.0)
		var h: float = CLOUD_H * (0.8 + c.get("speed", 0.08) * 1.5)
		
		# Outline — draw cloud shape slightly larger in dark gray (8-directional)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for ox in [-2, 0, 2]:
			for oy in [-2, 0, 2]:
				if ox == 0 and oy == 0:
					continue
				_draw_cloud_shape(x + ox, y + oy, w, h, LINE_COLOR)
		
		# Fill
		_draw_cloud_shape(x, y, w, h, FILL_COLOR)

func _draw_cloud_shape(x: float, y: float, w: float, h: float, color: Color) -> void:
	# Rounded cloud shape built from overlapping ellipses
	var bot: float = y + h
	var mid: float = y + h * 0.3
	var left: float = x
	var right: float = x + w
	
	# Base body — rounded rectangle
	draw_rect(Rect2(left + 6, mid, w - 12, h * 0.5), color)
	draw_rect(Rect2(left + 2, mid + h * 0.15, w - 4, h * 0.2), color)
	
	# Bottom half-ellipse
	draw_circle(Vector2(left + w * 0.3, bot - 4), h * 0.35, color)
	draw_circle(Vector2(left + w * 0.5, bot - 3), h * 0.4, color)
	draw_circle(Vector2(left + w * 0.7, bot - 4), h * 0.35, color)
	
	# Top bumps
	draw_circle(Vector2(left + 10, mid + 2), h * 0.25, color)
	draw_circle(Vector2(left + w * 0.3, mid), h * 0.35, color)
	draw_circle(Vector2(left + w * 0.5, mid), h * 0.38, color)
	draw_circle(Vector2(left + w * 0.7, mid), h * 0.35, color)
	draw_circle(Vector2(right - 12, mid + 2), h * 0.25, color)
	
	# Connector fill
	draw_rect(Rect2(left + 6, mid - h * 0.08, w - 12, h * 0.22), color)
