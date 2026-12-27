extends Node
## Efek suara dasar yang dibuat dari rumus sendiri, tanpa berkas audio pihak ketiga.

const RATE := 22050

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _last_played := {}


func _ready() -> void:
	_streams = {
		"throw": _make(0.16, func(t: float) -> float: return randf_range(-1, 1) * sin(t / 0.16 * PI) * 0.35),
		"impact": _make(0.18, func(t: float) -> float: return (sin(TAU * (190 - 500 * t) * t) + randf_range(-0.4, 0.4)) * exp(-t * 24) * 0.8),
		"wall": _make(0.2, func(t: float) -> float: return (sin(TAU * 85 * t) + randf_range(-0.3, 0.3)) * exp(-t * 20) * 0.7),
		"mutate": _make(0.4, func(t: float) -> float: return sin(TAU * (380 + 900 * t) * t) * (1 - t / 0.4) * 0.35),
		"shield": _make(0.35, func(t: float) -> float: return (sin(TAU * 990 * t) + sin(TAU * 1485 * t)) * exp(-t * 9) * 0.2),
		"join": _make(0.14, func(t: float) -> float: return sin(TAU * (660 if t < 0.07 else 880) * t) * exp(-t * 14) * 0.35),
		"alarm": _make(0.7, func(t: float) -> float: return signf(sin(TAU * (300 if fmod(t, 0.35) < 0.17 else 230) * t)) * 0.18 * (1 - t / 0.7)),
		"roar": _make(0.9, func(t: float) -> float: return (sin(TAU * (75 + 25 * sin(t * 9)) * t) + randf_range(-0.35, 0.35)) * sin(t / 0.9 * PI) * 0.7),
		"slam": _make(0.45, func(t: float) -> float: return (sin(TAU * (70 - 60 * t) * t) + randf_range(-0.5, 0.5) * exp(-t * 18)) * exp(-t * 7)),
		"win": _make(0.6, func(t: float) -> float: return sin(TAU * [523, 659, 784, 1046][mini(3, int(t / 0.13))] * t) * 0.3 * (1 - t / 0.6)),
	}
	for i in 8:
		var player := AudioStreamPlayer.new()
		player.volume_db = -6
		add_child(player)
		_players.append(player)


func play(sound: String, min_gap := 0.08) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_played.get(sound, -1.0) < min_gap:
		return
	for player in _players:
		if not player.playing:
			_last_played[sound] = now
			player.stream = _streams[sound]
			player.pitch_scale = randf_range(0.94, 1.06)
			player.play()
			return


func _make(length: float, wave: Callable) -> AudioStreamWAV:
	var data := PackedByteArray()
	var count := int(length * RATE)
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(wave.call(float(i) / RATE), -1, 1) * 32000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
