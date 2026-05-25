extends Node
## Procedural 8-bit chiptune BGM — no external files needed

const SAMPLE_RATE := 22050
const AMPLITUDE := 0.06  # subtle "淡淡" volume

var _time: float = 0.0
var _playback: AudioStreamGeneratorPlayback

# ── 8-bit melody patterns ──────────────────────────────────
# Simple pentatonic melody in C major, endless-runner vibe
# Each note: [semitone_from_c4, duration_in_beats]

var _melody: Array = [
	[0, 0.5], [2, 0.5], [4, 1.0], [7, 0.5], [5, 0.5],
	[4, 0.5], [2, 0.5], [0, 2.0],
	[-1, 0.5], [2, 0.5], [5, 1.0], [9, 0.5], [7, 0.5],
	[5, 0.5], [4, 0.5], [2, 1.5],
	[0, 0.5], [2, 0.5], [4, 1.0], [5, 0.5], [4, 0.5, "accent"],
	[2, 0.5], [4, 0.5], [5, 2.0],
	[7, 0.5], [5, 0.5], [4, 0.5], [2, 0.5],
	[0, 1.0], [2, 1.0], [4, 2.0],
]

var _pattern_duration: float = 0.0
var _note_idx: int = 0
var _note_timer: float = 0.0
var _note_freq: float = 0.0
var _bpm: float = 105.0

func _ready() -> void:
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = SAMPLE_RATE
	generator.buffer_length = 0.05
	
	var player := AudioStreamPlayer.new()
	player.stream = generator
	player.volume_db = -8.0
	player.bus = "Master"
	add_child(player)
	player.play()
	
	_playback = player.get_stream_playback() as AudioStreamGeneratorPlayback
	
	# Calc total pattern length in seconds
	var beat_sec := 60.0 / _bpm
	for n in _melody:
		_pattern_duration += n[1] * beat_sec

func _process(_delta: float) -> void:
	var to_fill := _playback.get_frames_available()
	for i in range(to_fill):
		advance_sequencer()
		var sample := synth_frame() * AMPLITUDE
		_playback.push_frame(Vector2(sample, sample))
		_time += 1.0 / SAMPLE_RATE

func advance_sequencer() -> void:
	if _note_timer <= 0:
		if _note_idx >= _melody.size():
			_note_idx = 0
		var n: Array = _melody[_note_idx]
		var semitone: int = n[0]
		_note_freq = 261.63 * pow(2.0, semitone / 12.0)  # C4 = 261.63 Hz
		_note_timer = n[1] * (60.0 / _bpm)
		_note_idx += 1
	else:
		_note_timer -= 1.0 / SAMPLE_RATE

func synth_frame() -> float:
	# ── Lead: square wave (50% duty) ──
	var s: float = saw(_note_freq * 1.0, 0.5)
	var sq: float = square(_note_freq * 1.0, 0.5)
	var lead := s * 0.3 + sq * 0.7
	
	# ── Sub bass: triangle one octave down ──
	var bass := tri(_note_freq * 0.5, 0.35) * 0.25
	
	# ── Arp echo: square two octaves up ──
	var arp := square(_note_freq * 2.0, 0.15) * 0.1
	
	# ── Noise hats (8th-note pulse) ──
	var beat_sec := 60.0 / _bpm
	var tick := fmod(_time, beat_sec * 0.5) < 0.02
	var hat := noise() * 0.06 if tick else 0.0
	
	# ── Kick drum (on beat 1 & 3) ──
	var bar_time := fmod(_time, beat_sec * 4.0)
	var kick_hit: bool = bar_time < 0.04 or abs(bar_time - beat_sec * 2.0) < 0.04
	var kick_env := exp(-bar_time * 30.0) if kick_hit else exp(-fmod(bar_time - beat_sec * 2.0, beat_sec * 2.0) * 30.0) if bar_time > beat_sec * 2.0 else 0.0
	var kick := sin(bar_time * 300.0 * PI) * kick_env * 0.2
	
	# ── Snare on beat 2 & 4 ──
	var sn_hit: bool = abs(bar_time - beat_sec * 1.0) < 0.03 or abs(bar_time - beat_sec * 3.0) < 0.03
	var sn := noise() * 0.1 if sn_hit else 0.0
	
	return clamp(lead + bass + arp + hat + kick + sn, -1.0, 1.0)

# ── Waveform helpers ──
func square(freq: float, pw: float = 0.5) -> float:
	var phase := fmod(_time * freq, 1.0)
	return 1.0 if phase < pw else -1.0

func saw(freq: float, _pw: float = 0.5) -> float:
	var phase := fmod(_time * freq, 1.0)
	return (phase - 0.5) * 2.0

func tri(freq: float, _pw: float = 0.5) -> float:
	var phase := fmod(_time * freq, 1.0)
	return (abs(phase - 0.5) * 4.0 - 1.0)

func noise() -> float:
	return randf() * 2.0 - 1.0
