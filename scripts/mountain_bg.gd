extends Node2D
## Parallax mountain background — 3 layers with organic rounded peaks
## Each mountain drawn as a separate trapezoid + rounded top

var _layers: Array[Array] = [[], [], []]
var _is_night: bool = false

const LAYER_CFG := [
	{"parallax": 0.06, "h_min": 70.0, "h_max": 140.0, "w_base": 130.0, "alpha": 0.16, "n_alpha": 0.20},
	{"parallax": 0.12, "h_min": 35.0, "h_max": 85.0,  "w_base": 95.0,  "alpha": 0.26, "n_alpha": 0.30},
	{"parallax": 0.20, "h_min": 12.0, "h_max": 45.0,  "w_base": 65.0,  "alpha": 0.38, "n_alpha": 0.42},
]

const DAY_COLOR_BASE := Color(0.72, 0.72, 0.74)
const NIGHT_COLOR_BASE := Color(0.12, 0.12, 0.15)
const BASE_Y: float = 0.0

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("mt_seed_2024")
	for li in range(3):
		_gen(_layers[li], -300.0, 1500.0, li, rng)
	Global.night_changed.connect(_on_night)

func _gen(arr: Array, from_x: float, to_x: float, li: int, rng: RandomNumberGenerator) -> void:
	var cfg: Dictionary = LAYER_CFG[li]
	var x: float = from_x
	while x < to_x:
		rng.seed = (hash("ly" + str(li)) + int(x / 20.0) * 31) & 0x7FFFFFFF
		var h: float = rng.randf_range(cfg["h_min"], cfg["h_max"])
		var w: float = cfg["w_base"] * rng.randf_range(0.5, 1.6)
		var skew: float = rng.randf_range(-0.3, 0.3)
		var flat: float = rng.randf_range(0.15, 0.55)
		arr.append({"x": x, "h": h, "w": w, "skew": skew, "flat": flat})
		x += w * rng.randf_range(0.35, 0.65)

func _on_night(night: bool) -> void:
	_is_night = night
	queue_redraw()

func _process(delta: float) -> void:
	if not Global.game_started or Global.is_game_over:
		queue_redraw()
		return
	var speed: float = Global.game_speed * delta
	for li in range(3):
		for m in _layers[li]:
			m["x"] -= speed * LAYER_CFG[li]["parallax"]
		while _layers[li].size() > 0 and _layers[li][0]["x"] < -400:
			_layers[li].pop_front()
	var vw: float = get_viewport_rect().size.x
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("mt_seed_2024")
	for li in range(3):
		var rightmost: float = -9999.0
		for m in _layers[li]:
			if m["x"] > rightmost:
				rightmost = m["x"]
		if rightmost < vw + 300:
			_gen(_layers[li], rightmost + 10.0, vw + 700.0, li, rng)
	queue_redraw()

func _draw() -> void:
	var base_col := NIGHT_COLOR_BASE if _is_night else DAY_COLOR_BASE
	var vw: float = get_viewport_rect().size.x
	for li in range(2, -1, -1):  # draw near-to-far for correct overlap
		var cfg: Dictionary = LAYER_CFG[li]
		var alpha: float = cfg["n_alpha"] if _is_night else cfg["alpha"]
		var col := Color(base_col.r, base_col.g, base_col.b, alpha)
		for m in _layers[li]:
			var cx: float = m["x"]
			var h: float = m["h"]
			var w: float = m["w"]
			if cx + w < -30 or cx - w > vw + 30:
				continue
			_draw_one_mountain(cx, h, w, m["skew"], m["flat"], col)

func _draw_one_mountain(cx: float, h: float, w: float, skew: float, flat: float, color: Color) -> void:
	var px: float = cx + skew * w * 0.4        # peak x offset
	var lx: float = cx - w * 0.45               # left base
	var rx: float = cx + w * 0.45               # right base
	
	# Rounded peak: flatness determines how wide the rounded top is
	var peak_r: float = max(4.0, w * 0.08 + h * flat * 0.3)  # peak round radius
	var top_y: float = BASE_Y - h + peak_r * 0.5
	
	# Build polygon: left base → up left slope → arc across top → down right slope → right base
	var pts := PackedVector2Array()
	pts.append(Vector2(lx, BASE_Y))
	
	# Left slope (few steps with slight curve)
	var ls_w: float = px - lx
	for s in range(6):
		var t: float = float(s) / 6.0
		var cx2: float = lx + ls_w * t
		var cy: float = BASE_Y - h * (t * t * (3.0 - 2.0 * t))  # smoothstep-like
		pts.append(Vector2(cx2, cy))
	
	# Rounded peak arc
	var arc_pts: int = 8
	for ai in range(arc_pts + 1):
		var angle: float = PI + (float(ai) / arc_pts) * PI  # from PI to 2*PI
		var ax: float = px + cos(angle) * peak_r * 0.7
		var ay: float = top_y + sin(angle) * peak_r
		pts.append(Vector2(ax, ay))
	
	# Right slope down
	var rs_w: float = rx - px
	for s in range(6, -1, -1):
		var t: float = float(s) / 6.0
		var cx2: float = px + rs_w * (1.0 - t)
		var cy: float = BASE_Y - h * (t * t * (3.0 - 2.0 * t))
		pts.append(Vector2(cx2, cy))
	
	pts.append(Vector2(rx, BASE_Y))
	
	draw_colored_polygon(pts, color)
