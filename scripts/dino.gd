extends CharacterBody2D
## Chrome Dino — sprite-animated player with input fallbacks

const JUMP_VELOCITY: float = -600.0
const GRAVITY: float = 2000.0
const DUCK_GRAVITY_MULT: float = 3.0

var sfx_jump: AudioStreamWAV
var _sfx_players: Array[AudioStreamPlayer] = []

enum State { RUNNING, JUMPING, DUCKING, DEAD }
var state: int = State.RUNNING

# Animation
var frame_timer: float = 0.0
var anim_frame: int = 0
var blink_timer: float = 0.0
var blink_visible: bool = true

# Spritesheet regions — Chromium LDPI TREX @ (848,2)
const TREX_X: int = 848
const TREX_Y: int = 2
const TREX_W: int = 44
const TREX_H: int = 47
const DUCK_W: int = 59
const DUCK_H: int = 25

func _ready() -> void:
	sfx_jump = _load_wav("res://assets/sounds/jump.wav")
	Global.night_changed.connect(_on_night)

func _load_wav(path: String) -> AudioStreamWAV:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return AudioStreamWAV.new()
	f.seek(22)
	var channels := f.get_16()
	var sample_rate := f.get_32()
	f.get_32()
	f.get_16()
	var bits := f.get_16()
	# Find "data" chunk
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

func _on_night(_night: bool) -> void:
	queue_redraw()

func _play_sfx(stream: AudioStream) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.finished.connect(_on_sfx_finished.bind(player))
	_sfx_players.append(player)
	get_tree().root.add_child(player)
	player.play()

func _on_sfx_finished(player: AudioStreamPlayer) -> void:
	_sfx_players.erase(player)
	player.queue_free()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for p in _sfx_players:
			if is_instance_valid(p):
				p.queue_free()
		_sfx_players.clear()

func _physics_process(delta: float) -> void:
	if not Global.game_started or Global.is_game_over:
		if state == State.JUMPING:
			velocity.y += GRAVITY * delta
			move_and_slide()
		return
	
	handle_input()
	velocity.y += GRAVITY * delta
	
	if state == State.DUCKING and velocity.y >= 0.0:
		velocity.y += GRAVITY * (DUCK_GRAVITY_MULT - 1.0) * delta
	
	move_and_slide()
	
	if is_on_floor():
		if state != State.DUCKING:
			state = State.RUNNING
		velocity.y = 0.0
	
	update_animation(delta)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not Global.game_started or Global.is_game_over:
		return
	if event is InputEventKey:
		var key: Key = (event as InputEventKey).physical_keycode
		if event.pressed and not event.echo:
			if key == KEY_SPACE or key == KEY_UP or key == KEY_W:
				if is_on_floor() or state == State.RUNNING:
					velocity.y = JUMP_VELOCITY
					state = State.JUMPING
					_play_sfx(sfx_jump)
			elif key == KEY_DOWN or key == KEY_S:
				if is_on_floor():
					state = State.DUCKING
		elif not event.pressed:
			if key == KEY_DOWN or key == KEY_S:
				if state == State.DUCKING:
					state = State.RUNNING

func handle_input() -> void:
	# Primary input via action map
	if Input.is_action_just_pressed("jump"):
		if is_on_floor() or state == State.RUNNING:
			velocity.y = JUMP_VELOCITY
			state = State.JUMPING
			_play_sfx(sfx_jump)
	
	if Input.is_action_pressed("duck"):
		if is_on_floor():
			state = State.DUCKING
	elif not Input.is_action_pressed("duck") and state == State.DUCKING:
		state = State.RUNNING

func update_animation(delta: float) -> void:
	var sf: float = max(Global.game_speed / 400.0, 0.5)
	frame_timer += delta * sf
	
	match state:
		State.RUNNING:
			if frame_timer > 0.08:
				frame_timer = 0.0
				anim_frame = (anim_frame + 1) % 2
		State.JUMPING:
			anim_frame = 0
		State.DUCKING:
			if frame_timer > 0.12:
				frame_timer = 0.0
				anim_frame = (anim_frame + 1) % 2
	
	blink_timer += delta
	if blink_timer > 3.0 + randf() * 2.0:
		blink_timer = 0.0
		blink_visible = false
	elif blink_timer > 0.1:
		blink_visible = true

func die() -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	Global.end_game()
	velocity.y = -300
	queue_redraw()

func _draw() -> void:
	var src: Rect2i
	match state:
		State.RUNNING:
			src = Rect2i(TREX_X + (88 if anim_frame == 0 else 132), TREX_Y, TREX_W, TREX_H)
		State.JUMPING:
			src = Rect2i(TREX_X, TREX_Y, TREX_W, TREX_H)
		State.DUCKING:
			src = Rect2i(TREX_X + (264 if anim_frame == 0 else 323), TREX_Y, DUCK_W, DUCK_H)
		State.DEAD:
			src = Rect2i(TREX_X + 176, TREX_Y, TREX_W, TREX_H)
	
	var tex: Texture2D = preload("res://assets/sprites/offline-sprite.png")
	var sz := Vector2(DUCK_W if state == State.DUCKING else TREX_W, DUCK_H if state == State.DUCKING else TREX_H)
	draw_texture_rect_region(tex, Rect2(-sz.x / 2.0, -sz.y, sz.x, sz.y), src)
