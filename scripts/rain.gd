extends Node2D
## Rain overlay — \ shaped streaks across full screen
## CanvasLayer wrapper guarantees rendering above UI
## Detects drops hitting lake water surface → triggers ripple animation

var _drops: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _frame_rng := RandomNumberGenerator.new()
var _vwidth: float = 800.0
var _vheight: float = 600.0
var _ready_done: bool = false
var _lake = null
var _water_y: float = -999.0   # won't trigger until set

const POOL_SIZE := 120   # was 220 then 150 — perf
const RAIN_COLOR := Color(0.40, 0.62, 0.88, 1.0)   # moderate blue — alpha per drop

func _ready() -> void:
	_rng.seed = hash("rain_seed_25_may")
	_frame_rng.seed = hash("rain_frame_jit")
	_vwidth = get_viewport_rect().size.x
	_vheight = get_viewport_rect().size.y
	for _i in range(POOL_SIZE):
		_drops.append(_make(true))
	_ready_done = true
	call_deferred("_find_lake")

func _find_lake() -> void:
	_lake = get_node_or_null("/root/Main/Lake")
	# Also find water line from Ground directly (more reliable than lake deferred init)
	var gn := get_node_or_null("/root/Main/Ground")
	if gn:
		_water_y = gn.global_position.y

func _make(initial: bool) -> Dictionary:
	# Non-uniform x: cluster density with occasional gaps
	var band_noise := sin(_rng.randf() * TAU * 3.7) * 0.5 + 0.5  # 0→1
	var x_ex := _vwidth * (band_noise * band_noise)   # square for bias toward edges
	x_ex = x_ex * 1.15 - 80.0   # expand range + margin
	var x := clampf(x_ex, -80.0, _vwidth + 80.0)

	var y: float
	if initial:
		y = _rng.randf_range(-_vheight * 0.5, _vheight * 1.15)
	else:
		y = _rng.randf_range(-130.0, -15.0)
	
	var roll := _rng.randf()
	var speed: float
	if roll < 0.12:       speed = _rng.randf_range(130.0, 220.0)
	elif roll < 0.60:      speed = _rng.randf_range(280.0, 520.0)
	elif roll < 0.85:      speed = _rng.randf_range(560.0, 780.0)
	else:                  speed = _rng.randf_range(820.0, 1050.0)
	
	var streak := _rng.randf_range(6.0, 30.0)         # wider length range
	var alpha := _rng.randf_range(0.10, 0.32)
	var drift := _rng.randf_range(-28.0, 14.0)
	var jitter := _rng.randf_range(0.0, 4.5)
	var ang := deg_to_rad(_rng.randf_range(72.0, 82.0))  # varied angle, not uniform
	
	return {"x": x, "y": y, "prev_y": y, "speed": speed, "streak": streak,
			"alpha": alpha, "drift": drift, "jitter": jitter, "angle": ang,
			"hit_water": initial and y > _vheight * 0.5}

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if not _ready_done:
		return
	var dt := get_process_delta_time()
	if dt <= 0.0 or dt > 0.2:
		return
	
	_vwidth = get_viewport_rect().size.x
	_vheight = get_viewport_rect().size.y
	var margin := 60.0
	
	for drop in _drops:
		drop["prev_y"] = drop["y"]
		drop["y"] += drop["speed"] * dt
		drop["x"] += (drop["drift"] + _frame_rng.randf_range(-drop["jitter"], drop["jitter"])) * dt
		
		# Detect hitting water surface (independent of lake reference)
		if _water_y > 0.0 and not drop["hit_water"]:
			if drop["prev_y"] <= _water_y and drop["y"] > _water_y:
				drop["hit_water"] = true
				if _lake and _lake.has_method("spawn_splash"):
					_lake.spawn_splash(drop["x"])
		
		# Recycle off-screen
		if drop["y"] > _vheight + margin or drop["x"] < -margin or drop["x"] > _vwidth + margin:
			var n := _make(false)
			for k in n: drop[k] = n[k]
		
		if drop["y"] < -margin or drop["x"] < -margin or drop["x"] > _vwidth + margin:
			continue
		
		# Use per-drop random angle
		var ang: float = float(drop["angle"])
		var hdx: float = cos(ang) * drop["streak"] * 0.5
		var hdy: float = -sin(ang) * drop["streak"] * 0.5
		
		var col := Color(RAIN_COLOR.r, RAIN_COLOR.g, RAIN_COLOR.b, drop["alpha"])
		
		# Core streak — thicker line
		draw_line(
			Vector2(drop["x"] - hdx, drop["y"] - hdy),
			Vector2(drop["x"] + hdx, drop["y"] + hdy),
			col,
			1.2,
			true
		)
		# Subtle glow — offset copy at lower alpha
		var ox := cos(ang) * 0.6
		var oy := sin(ang) * 0.6
		var glow := Color(col.r, col.g, col.b, drop["alpha"] * 0.35)
		draw_line(
			Vector2(drop["x"] - hdx + ox, drop["y"] - hdy + oy),
			Vector2(drop["x"] + hdx + ox, drop["y"] + hdy + oy),
			glow,
			1.4,
			true
		)
