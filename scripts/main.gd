extends Node2D
## Main game scene — orchestrates game flow, UI, collision detection

@onready var dino = $Dino
@onready var ground = $Ground
@onready var spawner = $ObstacleSpawner
@onready var clouds = $Clouds
@onready var score_label: Label = $UI/Score
@onready var hi_label: Label = $UI/HI
@onready var start_label: Label = $UI/StartLabel
@onready var go_panel: Control = $UI/GameOver
@onready var go_score: Label = $UI/GameOver/ScoreText
@onready var go_hi: Label = $UI/GameOver/HI
@onready var restart_label: Label = $UI/GameOver/Restart
@onready var night_bg: ColorRect = $UI/NightBg

# Dino state constants (mirror dino.gd enum)
const ST_RUNNING: int = 0
const ST_JUMPING: int = 1
const ST_DUCKING: int = 2
const ST_DEAD: int = 3

# Sound effects (loaded manually from WAV to bypass import system)
var sfx_jump: AudioStreamWAV
var sfx_score: AudioStreamWAV
var sfx_death: AudioStreamWAV
var sfx_milestone: AudioStreamWAV
var _last_milestone: int = 0

# Pulse animation for start/restart prompts
var _pulse_time: float = 0.0
const PULSE_SPEED: float = 3.5

# Track active one-shot SFX players for cleanup
var _sfx_players: Array[AudioStreamPlayer] = []

func _ready() -> void:
	_setup_input_map()
	_load_sounds()
	
	Global.game_over.connect(_on_game_over)
	Global.score_changed.connect(_on_score)
	Global.night_changed.connect(_on_night)
	
	go_panel.visible = false
	start_label.visible = true
	hi_label.text = "HI " + str(Global.high_score).pad_zeros(5)
	score_label.text = "00000"
	night_bg.visible = false
	RenderingServer.set_default_clear_color(Color(0.82, 0.82, 0.82))
	
	print("[Main] Ready. Press Space/Up/W to start.")

func _setup_input_map() -> void:
	if not InputMap.has_action("jump"):
		InputMap.add_action("jump")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_SPACE
		InputMap.action_add_event("jump", ev)
		ev = InputEventKey.new()
		ev.physical_keycode = KEY_UP
		InputMap.action_add_event("jump", ev)
		ev = InputEventKey.new()
		ev.physical_keycode = KEY_W
		InputMap.action_add_event("jump", ev)
	if not InputMap.has_action("duck"):
		InputMap.add_action("duck")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_DOWN
		InputMap.action_add_event("duck", ev)
		ev = InputEventKey.new()
		ev.physical_keycode = KEY_S
		InputMap.action_add_event("duck", ev)

func _load_sounds() -> void:
	sfx_score = _load_wav("res://assets/sounds/score.wav")
	sfx_death = _load_wav("res://assets/sounds/death.wav")
	sfx_milestone = _load_wav("res://assets/sounds/milestone.wav")
	sfx_jump = _load_wav("res://assets/sounds/jump.wav")

func _load_wav(path: String) -> AudioStreamWAV:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		push_error("Cannot open: ", path)
		return AudioStreamWAV.new()
	f.seek(22)
	var channels := f.get_16()
	var sample_rate := f.get_32()
	f.get_32()
	f.get_16()
	var bits := f.get_16()
	f.seek(12)
	while f.get_position() < f.get_length():
		var chunk_id := f.get_buffer(4).get_string_from_ascii()
		var chunk_size := f.get_32()
		if chunk_id == "data":
			break
		f.seek(f.get_position() + chunk_size)
	var data_size := f.get_length() - f.get_position()
	var pcm := f.get_buffer(data_size)
	var stream := AudioStreamWAV.new()
	stream.data = pcm
	stream.format = AudioStreamWAV.FORMAT_16_BITS if bits == 16 else AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = sample_rate
	stream.stereo = channels == 2
	return stream

func _process(delta: float) -> void:
	# Pulse the active prompt label (arcade-style blink)
	_pulse_time += delta
	var alpha: float = 0.25 + 0.75 * abs(sin(_pulse_time * PULSE_SPEED))
	if start_label.visible:
		start_label.modulate.a = alpha
	if restart_label.visible and go_panel.visible:
		restart_label.modulate.a = alpha
	if not Global.game_started:
		return
	if Global.is_game_over:
		return
	check_collisions()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = (event as InputEventKey).physical_keycode
		if key == KEY_SPACE or key == KEY_UP or key == KEY_W or key == KEY_DOWN or key == KEY_S:
			if not Global.game_started:
				start_game()
			elif Global.is_game_over:
				restart_game()

func _play_sfx(stream: AudioStream) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.finished.connect(_on_sfx_finished.bind(player))
	_sfx_players.append(player)
	add_child(player)
	player.play()

func _on_sfx_finished(player: AudioStreamPlayer) -> void:
	_sfx_players.erase(player)
	player.queue_free()

func start_game() -> void:
	Global.start_game()
	start_label.visible = false
	start_label.modulate = Color.WHITE
	go_panel.visible = false
	score_label.text = "00000"
	_last_milestone = 0
	spawner.clear_all()

func restart_game() -> void:
	spawner.clear_all()
	ground.scroll_offset = 0.0
	dino.position = Vector2(100, 380)
	dino.velocity = Vector2.ZERO
	dino.set("state", ST_RUNNING)
	dino.set("anim_frame", 0)
	dino.set("frame_timer", 0.0)
	dino.set("blink_visible", true)
	dino.set("blink_timer", 0.0)
	dino.queue_redraw()
	go_panel.visible = false
	hi_label.text = "HI " + str(Global.high_score).pad_zeros(5)
	restart_label.modulate = Color.WHITE
	_last_milestone = 0
	Global.start_game()

func check_collisions() -> void:
	var dstate: int = dino.get("state")
	var dr: Rect2
	if dstate == ST_DUCKING:
		dr = Rect2(dino.position.x - 20, dino.position.y - 25, 40, 25)
	else:
		dr = Rect2(dino.position.x - 16, dino.position.y - 44, 32, 44)
	dr = Rect2(dr.position + Vector2(3, 3), dr.size - Vector2(6, 6))
	for obs in spawner.obstacles:
		if not is_instance_valid(obs):
			continue
		var or2: Rect2 = obs.get_collision_rect()
		or2 = Rect2(or2.position + Vector2(2, 2), or2.size - Vector2(4, 4))
		if dr.intersects(or2):
			dino.die()
			return

func _on_score(s: int) -> void:
	score_label.text = str(s).pad_zeros(5)
	_play_sfx(sfx_score)
	if s > 0 and s % 100 == 0 and s != _last_milestone:
		_last_milestone = s
		_play_sfx(sfx_milestone)

func _on_game_over() -> void:
	_play_sfx(sfx_death)
	go_panel.visible = true
	go_score.text = str(Global.score).pad_zeros(5)
	go_hi.text = str(Global.high_score).pad_zeros(5)

func _on_night(night: bool) -> void:
	var c := Color(0.129, 0.129, 0.129) if night else Color(0.82, 0.82, 0.82)
	RenderingServer.set_default_clear_color(c)
	night_bg.visible = night

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for p in _sfx_players:
			if is_instance_valid(p):
				p.queue_free()
		_sfx_players.clear()
