extends Node2D
## Lake: water surface + reflections + rain-splash ripples
## Performance: heavily reduced draw calls vs previous version

var _dino; var _spawner; var _ground_node
var _tex: Texture2D
var _ground_y: float = 0.0
var _time: float = 0.0
var _ready_done: bool = false

# ── Water ripple lines ──
const RIPPLES       := 80    # main (was 120)
const RIPPLES_FINE  := 40    # fine (was 60)
const PERSP_POW     := 1.12
const R_CLR  := Color(0.42, 0.60, 0.80, 1.0)
const W_AMP  := 2.0
const W_FREQ := 4.0
const R_SEGMENTS := 10        # segments per ripple (was 22)

# ── Horizon band ──
const HORIZON_BANDS := 4     # was 6
const HORIZON_CLR   := Color(0.55, 0.72, 0.88, 0.12)

# ── Sparkles ──
const SPARK_CLR := Color(0.75, 0.88, 1.0, 0.35)
const SPARKS := 18           # was 50 then 25

# ── Rain splash / ripple ──
const RIPPLE_RINGS := 5      # was 10 — fewer rings, bigger spacing
const RIPPLE_MAX_R := 44.0    # bigger base per ring
const RIPPLE_FLAT  := 0.30
const SPLASH_PARTS := 4       # was 5 — cut one droplet
const RIPPLE_CLR   := Color(0.75, 0.88, 1.0, 1.0)
const SPLASH_CLR   := Color(0.85, 0.92, 1.0, 1.0)

# ── Reflections ──
const R_ALPHA    := 0.40
const R_GRASS_A  := 0.28
const R_CACTUS_A := 0.35
const R_BIRD_A   := 0.30
const WAVE_SHIFT := 1.8

# ── Sprite atlas ──
const TREX_X:int=848; const TREX_Y:int=2; const TREX_W:int=44; const TREX_H:int=47
const DUCK_W:int=59;  const DUCK_H:int=25
const CS_X:int=228;   const CS_Y:int=2;   const CS_W:int=17;   const CS_H:int=35
const CL_X:int=332;   const CL_Y:int=2;   const CL_W:int=25;   const CL_H:int=50
const BD_X:int=134;   const BD_Y:int=2;   const BD_W:int=46;   const BD_H:int=40

enum DState { RUNNING, JUMPING, DUCKING, DEAD }
const REFLECT_STRIPS  := 14
const REFLECT_WAVE_AMP := 2.8

# ── Arrays ──
var _phases: Array[float] = []
var _fine_phases: Array[float] = []
var _sparks: Array[Dictionary] = []
var _splashes: Array[Dictionary] = []
var _ripple_rings: Array[Dictionary] = []
var _impact_rng := RandomNumberGenerator.new()

func _ready() -> void:
	_tex = preload("res://assets/sprites/offline-sprite.png")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("lake_25may")
	_phases.resize(RIPPLES)
	_fine_phases.resize(RIPPLES_FINE)
	for i in RIPPLES:      _phases[i] = rng.randf() * TAU
	for i in RIPPLES_FINE: _fine_phases[i] = rng.randf() * TAU
	
	_sparks.resize(SPARKS)
	for i in SPARKS:
		_sparks[i] = {"t": rng.randf(), "ph": rng.randf() * TAU,
			"fr": rng.randf_range(3.0, 7.0), "xp": rng.randf() * TAU, "xf": rng.randf_range(0.3, 0.9)}
	
	_impact_rng.seed = hash("lake_impact")
	call_deferred("_find_nodes")

func _find_nodes() -> void:
	var gn := get_node("../Ground")
	if gn: _ground_y = gn.global_position.y; _ground_node = gn
	_dino = get_node("../Dino")
	_spawner = get_node("../ObstacleSpawner")
	_ready_done = true

func _process(delta: float) -> void:
	_time += delta
	_animate_splashes(delta)
	queue_redraw()

# ═══════════════════════════════════════════
# RAIN SPLASH — public API called by rain.gd
# ═══════════════════════════════════════════

func spawn_splash(x: float) -> void:
	if _ground_y == 0: return
	
	var vh := get_viewport_rect().size.y
	var lake_h := vh + 100.0 - _ground_y
	if lake_h < 20: lake_h = 200.0
	
	# Impact flash
	_splashes.append({
		"x": x, "y": _ground_y,
		"vx": 0.0, "vy": 0.0,
		"life": 0.0, "max_life": 0.10,
		"r": 2.8,
	})
	
	# Splash droplets — 55% upward, 45% down into lake
	for _p in range(SPLASH_PARTS):
		var up: bool = _impact_rng.randf() < 0.55
		var angle: float
		if up:
			angle = deg_to_rad(_impact_rng.randf_range(200.0, 340.0))
		else:
			angle = deg_to_rad(_impact_rng.randf_range(20.0, 160.0))
		var speed: float = _impact_rng.randf_range(25.0, 65.0)
		_splashes.append({
			"x": x, "y": _ground_y,
			"vx": cos(angle) * speed,
			"vy": sin(angle) * speed * (0.6 if not up else 0.8),
			"life": 0.0, "max_life": 0.25 + _impact_rng.randf() * 0.14,
			"r": _impact_rng.randf_range(0.8, 2.0),
		})
	
	# Ripple rings — 5 rings spanning full lake depth
	for ring in range(RIPPLE_RINGS):
		var dt: float = float(ring) / float(RIPPLE_RINGS - 1)
		var depth: float = 4.0 + dt * (lake_h - 10.0)
		_ripple_rings.append({
			"x": x, "y": _ground_y + depth,
			"radius": 0.0,
			"max_r": RIPPLE_MAX_R + ring * 18.0,
			"alpha": 0.65 - dt * 0.52,
			"delay": ring * 0.18,
			"life": 0.0,
			"max_life": 0.5 + dt * 0.45,
		})

func _animate_splashes(delta: float) -> void:
	var i := 0
	while i < _splashes.size():
		var sp: Dictionary = _splashes[i]
		sp["vx"] = float(sp["vx"]) * 0.95
		sp["vy"] = float(sp["vy"]) + 120.0 * delta
		sp["x"] = float(sp["x"]) + float(sp["vx"]) * delta
		sp["y"] = float(sp["y"]) + float(sp["vy"]) * delta
		sp["life"] = float(sp["life"]) + delta
		if float(sp["life"]) >= float(sp["max_life"]):
			_splashes.remove_at(i)
		else:
			i += 1
	
	i = 0
	while i < _ripple_rings.size():
		var rr: Dictionary = _ripple_rings[i]
		if float(rr["life"]) < float(rr["delay"]):
			rr["life"] = float(rr["life"]) + delta
			i += 1
			continue
		var active: float = float(rr["life"]) - float(rr["delay"])
		var t: float = active / float(rr["max_life"])
		rr["radius"] = rr["max_r"] * ease(t, -1.2)
		rr["life"] = float(rr["life"]) + delta
		if t >= 1.0:
			_ripple_rings.remove_at(i)
		else:
			i += 1

# ═══════════════════════════════════════════
# DRAW — water base redrawn every 2nd frame to save perf
# ═══════════════════════════════════════════

func _draw() -> void:
	if not _ready_done: return
	if _ground_y == 0:
		if has_node("../Ground"): _ground_y = get_node("../Ground").global_position.y
		else: return
	
	var vw := get_viewport_rect().size.x
	var vh := get_viewport_rect().size.y
	var wh := vh + 100.0 - _ground_y
	
	# Water base — every frame (no skipping — causes flicker)
	_draw_wash(vw, wh)
	_draw_horizon(vw, wh)
	_draw_ripples(vw, wh, RIPPLES, _phases, W_AMP, W_FREQ, 0.05, 0.28, 0.25, 1.1)
	_draw_ripples(vw, wh, RIPPLES_FINE, _fine_phases, W_AMP * 0.35, W_FREQ * 1.6, 0.03, 0.15, 0.18, 0.55)
	_draw_sparkles(vw, wh)
	
	# Rain splashes & ripples — always drawn
	_draw_splashes()
	_draw_ripple_rings()
	
	# Reflections — every frame (needed for dino/cacti movement)
	_draw_grass_refl()
	_draw_obstacle_refl()
	_draw_dino_refl()

# ═══════════════════════════════════════════
# Water surface
# ═══════════════════════════════════════════

func _draw_wash(vw: float, wh: float) -> void:
	var col := Color(0.10, 0.18, 0.28, 0.05)
	draw_rect(Rect2(0, _ground_y, vw, wh), col)

func _draw_horizon(vw: float, wh: float) -> void:
	for i in range(HORIZON_BANDS):
		var t0: float = float(i) / HORIZON_BANDS * 0.18
		var t1: float = float(i+1) / HORIZON_BANDS * 0.18
		var fade := 1.0 - float(i) / HORIZON_BANDS
		var col := HORIZON_CLR; col.a *= fade
		draw_rect(Rect2(0, _ground_y + t0 * wh, vw, (t1 - t0) * wh), col)

func _draw_ripples(vw: float, wh: float,
		count: int, ph: Array[float], amp: float, freq: float,
		a_lo: float, a_hi: float, lw_lo: float, lw_hi: float) -> void:
	for i in range(count):
		var t: float = float(i) / float(count - 1)
		var pt: float = pow(t, PERSP_POW)
		var y := _ground_y + pt * wh
		var alpha: float = lerpf(a_lo, a_hi, pt)
		var lw: float = lerpf(lw_lo, lw_hi, pt)
		var fa: float = amp * (0.2 + 0.8 * pt)
		var phase: float = ph[i] + _time * lerpf(0.6, 2.2, pt)
		var col := Color(R_CLR.r, R_CLR.g, R_CLR.b, alpha)
		var pts := PackedVector2Array()
		for s in range(R_SEGMENTS + 1):
			var st: float = float(s) / R_SEGMENTS
			var sx: float = st * vw
			var wave: float = sin(st * freq * 3.5 + phase) * fa
			pts.append(Vector2(sx, y + wave))
		draw_polyline(pts, col, lw, true)

func _draw_sparkles(vw: float, wh: float) -> void:
	for sp in _sparks:
		var sd: float = pow(float(sp["t"]), 1.3)
		var sy: float = _ground_y + sd * wh
		var sx: float = sin(float(sp["xp"]) + _time * float(sp["xf"])) * vw * 0.42 + vw * 0.5
		var bright: float = sin(_time * float(sp["fr"]) + float(sp["ph"])) * 0.5 + 0.5
		if bright > 0.5 and sx > 4 and sx < vw - 4:
			var r := lerpf(0.5, 1.8, sd)
			var a := bright * lerpf(0.12, 0.50, sd)
			draw_circle(Vector2(sx, sy), r, Color(SPARK_CLR.r, SPARK_CLR.g, SPARK_CLR.b, a))

# ═══════════════════════════════════════════
# Rain splashes & ripple rings
# ═══════════════════════════════════════════

func _draw_splashes() -> void:
	for sp in _splashes:
		var t: float = float(sp["life"]) / float(sp["max_life"])
		var alpha: float = 1.0 - t
		var col := Color(SPLASH_CLR.r, SPLASH_CLR.g, SPLASH_CLR.b, alpha * 0.7)
		draw_circle(Vector2(float(sp["x"]), float(sp["y"])), float(sp["r"]), col)

func _draw_ripple_rings() -> void:
	for rr in _ripple_rings:
		if float(rr["life"]) < float(rr["delay"]): continue
		var active: float = float(rr["life"]) - float(rr["delay"])
		var t: float = active / float(rr["max_life"])
		var radius: float = float(rr["radius"])
		var alpha: float = float(rr["alpha"]) * (1.0 - t)
		var lw: float = lerpf(1.8, 0.3, t)
		var col := Color(RIPPLE_CLR.r, RIPPLE_CLR.g, RIPPLE_CLR.b, alpha)
		var cx: float = float(rr["x"])
		var cy: float = float(rr["y"])
		var n := 22   # was 40 — fewer segments for perf
		var pts := PackedVector2Array()
		for seg in range(n + 1):
			var a: float = float(seg) / n * TAU
			pts.append(Vector2(cx + cos(a) * radius, cy + sin(a) * radius * RIPPLE_FLAT))
		draw_polyline(pts, col, lw, true)

# ═══════════════════════════════════════════
# Reflections
# ═══════════════════════════════════════════

func _draw_grass_refl() -> void:
	if _ground_node == null or not is_instance_valid(_ground_node): return
	var gd: Array = _ground_node.grass_positions
	if gd.is_empty(): return
	var scroll: float = _ground_node.scroll_offset
	for t in gd:
		var gx: float = t["x"] - scroll
		if gx < -20 or gx > get_viewport_rect().size.x + 20: continue
		var ws: float = sin(_time * 1.8 + gx * 0.05) * WAVE_SHIFT * 0.6
		for i in range(t["blades"]):
			var bh: float = t["heights"][i]
			var cw: float = bh * 0.35
			var bx: float = gx + (i - (t["blades"] - 1) * 0.5) * cw * 1.5 + ws
			var pts := PackedVector2Array([
				Vector2(bx - cw, _ground_y),
				Vector2(bx + cw, _ground_y),
				Vector2(bx, _ground_y + bh),
			])
			var col: Color = t["colors"][i]; col.a *= R_GRASS_A
			draw_colored_polygon(pts, col)

func _draw_obstacle_refl() -> void:
	if _spawner == null or not is_instance_valid(_spawner): return
	for obs in _spawner.obstacles:
		if not is_instance_valid(obs): continue
		var ox: float = obs.position.x
		if ox < -80 or ox > get_viewport_rect().size.x + 80: continue
		var ws: float = sin(_time * 2.2 + ox * 0.04) * WAVE_SHIFT
		if obs.get("wing_frame") != null:
			_draw_bird_flip(obs, ox, obs.position.y, ws)
		elif obs.get("cactus_type") != null:
			_draw_cactus_flip(obs, ox, ws)

func _draw_cactus_flip(obs, ox: float, ws: float) -> void:
	var ct: int = obs.cactus_type
	var mod := Color(1, 1, 1, R_CACTUS_A)
	match ct:
		0: _flip(Rect2i(CS_X, CS_Y, CS_W, CS_H), ox, 0, CS_W, CS_H, ws, mod)
		1: _flip(Rect2i(CS_X+CS_W+1, CS_Y, CS_W, CS_H), ox, 0, CS_W, CS_H, ws, mod)
		2: _flip(Rect2i(CL_X, CL_Y, CL_W, CL_H), ox, 0, CL_W, CL_H, ws, mod)
		3: _flip(Rect2i(CL_X+CL_W+1, CL_Y, CL_W, CL_H), ox, 0, CL_W, CL_H, ws, mod)
		4:
			_flip(Rect2i(CS_X, CS_Y, CS_W, CS_H), ox-8, 0, CS_W, CS_H, ws, mod)
			_flip(Rect2i(CL_X, CL_Y, CL_W, CL_H), ox+6, 0, CL_W, CL_H, ws, mod)
		5:
			_flip(Rect2i(CS_X, CS_Y, CS_W, CS_H), ox-10, 0, CS_W, CS_H, ws, mod)
			_flip(Rect2i(CS_X+CS_W+1, CS_Y, CS_W, CS_H), ox+3, 6, CS_W, CS_H, ws, mod)

func _draw_bird_flip(obs, ox: float, oy: float, ws: float) -> void:
	var wf: int = obs.wing_frame
	var mod := Color(1, 1, 1, R_BIRD_A)
	_flip(Rect2i(BD_X + wf * BD_W, BD_Y, BD_W, BD_H), ox, _ground_y - oy, BD_W, BD_H, ws, mod)

func _flip(src: Rect2i, wx: float, ye: float, w: float, h: float, xo: float, mod: Color) -> void:
	draw_set_transform(Vector2(wx + xo, _ground_y + ye), 0.0, Vector2(1, -1))
	draw_texture_rect_region(_tex, Rect2(-w * 0.5, -h, w, h), src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_dino_refl() -> void:
	if _dino == null or not is_instance_valid(_dino): return
	if _dino.state == DState.DEAD: return
	var src: Rect2i; var sz: Vector2
	var ds: int = _dino.state; var af: int = _dino.anim_frame
	match ds:
		DState.RUNNING:
			src=Rect2i(TREX_X+(88 if af==0 else 132), TREX_Y, TREX_W, TREX_H)
			sz=Vector2(TREX_W, TREX_H)
		DState.JUMPING:
			src=Rect2i(TREX_X, TREX_Y, TREX_W, TREX_H); sz=Vector2(TREX_W, TREX_H)
		DState.DUCKING:
			src=Rect2i(TREX_X+(264 if af==0 else 323), TREX_Y, DUCK_W, DUCK_H); sz=Vector2(DUCK_W, DUCK_H)
		_: return
	var dx: float = _dino.global_position.x
	var rx: float = dx - sz.x * 0.5 + (_ground_y - (_dino.global_position.y - sz.y)) * 0.06
	var sh: float = sz.y / float(REFLECT_STRIPS)
	for i in range(REFLECT_STRIPS):
		var sy: float = float(i) * sh; var dt: float = float(i) / REFLECT_STRIPS
		var wv: float = sin(_time * 2.5 + float(i) * 2.4 + dx * 0.02) * REFLECT_WAVE_AMP * (0.3 + dt * 0.7)
		var ss := Rect2i(src.position.x, src.position.y + int(sy), src.size.x, int(sh + 1.0))
		var sa := R_ALPHA * (1.0 - dt * 0.45)
		draw_texture_rect_region(_tex, Rect2(rx + wv, _ground_y + (sz.y - sy - sh), sz.x, sh), ss, Color(1,1,1,sa))
