extends Node2D
## Ground with dark horizon line + random grass tufts (decorative only)

var scroll_offset: float = 0.0
var grass_seed: int = 42
var grass_positions: Array[Dictionary] = []

const GROUND_Y: float = 0.0  # relative to node (at y=380 globally)
const LINE_COLOR := Color(0.32, 0.32, 0.32, 1.0)
const GRASS_COLORS: Array = [
	Color(0.45, 0.55, 0.38, 0.9),
	Color(0.40, 0.52, 0.36, 0.9),
	Color(0.48, 0.58, 0.40, 0.85),
	Color(0.38, 0.50, 0.34, 0.9),
]

func _ready() -> void:
	_generate_grass()

func _generate_grass() -> void:
	grass_positions.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = grass_seed
	var vw: float = get_viewport_rect().size.x
	var x: float = -100.0
	while x < vw + 200:
		var skip: float = rng.randf_range(40, 120)
		x += skip
		if x > vw + 200:
			break
		var h_base: float = rng.randf_range(4.0, 10.0)
		var blades: int = rng.randi_range(1, 3)
		var tuft: Dictionary = {"x": x, "blades": blades, "heights": [], "colors": []}
		for i in blades:
			tuft["heights"].append(rng.randf_range(h_base * 0.7, h_base))
			var ci: int = rng.randi() % GRASS_COLORS.size()
			tuft["colors"].append(GRASS_COLORS[ci])
		grass_positions.append(tuft)

func _process(delta: float) -> void:
	if not Global.game_started or Global.is_game_over:
		queue_redraw()
		return
	scroll_offset += Global.game_speed * delta
	var vw: float = get_viewport_rect().size.x
	# Fill grass on the right edge (use world-space coords)
	var rightmost_world: float = 0.0
	for g in grass_positions:
		if g["x"] > rightmost_world:
			rightmost_world = g["x"]
	while (rightmost_world - scroll_offset) < vw + 200:
		rightmost_world = _append_grass(rightmost_world)
	# Cull grass off left edge
	while grass_positions.size() > 0 and grass_positions[0]["x"] - scroll_offset < -60:
		grass_positions.pop_front()
	queue_redraw()

func _append_grass(from_x: float) -> float:
	# Appends a single grass tuft and returns the new rightmost x (global space)
	var rng := RandomNumberGenerator.new()
	rng.seed = grass_seed + grass_positions.size()
	var x: float = from_x + rng.randf_range(50, 130)
	var h_base: float = rng.randf_range(4.0, 10.0)
	var blades: int = rng.randi_range(1, 3)
	var tuft: Dictionary = {"x": x, "blades": blades, "heights": [], "colors": []}
	for i in blades:
		tuft["heights"].append(rng.randf_range(h_base * 0.7, h_base))
		var ci: int = rng.randi() % GRASS_COLORS.size()
		tuft["colors"].append(GRASS_COLORS[ci])
	grass_positions.append(tuft)
	return x

func _draw() -> void:
	var vw: float = get_viewport_rect().size.x
	# Ground line (double pixel for visibility)
	draw_line(Vector2(-50, GROUND_Y), Vector2(vw + 50, GROUND_Y), LINE_COLOR, 2.0)
	
	# Grass tufts
	for t in grass_positions:
		var gx: float = t["x"] - scroll_offset
		if gx < -20 or gx > vw + 20:
			continue
		var blades: int = t["blades"]
		var hh: Array = t["heights"]
		var cc: Array = t["colors"]
		for i in blades:
			var bh: float = hh[i]
			var cw: float = bh * 0.35
			_draw_grass_blade(gx + (i - (blades - 1) * 0.5) * cw * 1.5, GROUND_Y, cw, bh, cc[i])

func _draw_grass_blade(x: float, base_y: float, half_width: float, height: float, color: Color) -> void:
	# Simple triangular grass blade
	var pts := PackedVector2Array([
		Vector2(x - half_width, base_y),
		Vector2(x + half_width, base_y),
		Vector2(x, base_y - height)
	])
	draw_colored_polygon(pts, color)
