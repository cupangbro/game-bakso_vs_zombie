extends RefCounted
## Menurunkan mutu gambar saat FPS rendah dan menaikkannya lagi saat longgar.
## Hanya tampilan; aturan dan hasil tempur tidak berubah (GDD §20).

enum Level { HIGH, MEDIUM, LOW }

const NAMES: Array[String] = ["tinggi", "sedang", "rendah"]
const WINDOW := 2.0
const LOW_FPS := 40.0
const GOOD_FPS := 55.0
const RAISE_AFTER := 20.0
const MAX_RAISE_AFTER := 320.0

var level := Level.HIGH
var automatic := true

var _time := 0.0
var _frames := 0
var _good_time := 0.0
var _raise_after := RAISE_AFTER
var _just_raised := false


## Mengembalikan true saat tingkatnya berubah.
func sample(delta: float) -> bool:
	if not automatic:
		return false
	_time += delta
	_frames += 1
	if _time < WINDOW:
		return false
	var fps := _frames / _time
	var elapsed := _time
	_time = 0.0
	_frames = 0
	if fps < LOW_FPS:
		_good_time = 0.0
		if level == Level.LOW:
			return false
		if _just_raised:
			# Kenaikan tadi terlalu berat; tunggu lebih lama sebelum mencoba lagi, supaya tidak bolak-balik.
			_raise_after = minf(_raise_after * 2.0, MAX_RAISE_AFTER)
			_just_raised = false
		level = (level + 1) as Level
		return true
	_good_time = _good_time + elapsed if fps >= GOOD_FPS else 0.0
	if _good_time >= _raise_after and level != Level.HIGH:
		_good_time = 0.0
		_just_raised = true
		level = (level - 1) as Level
		return true
	return false


## Tombol host: otomatis, tinggi, sedang, rendah, lalu kembali ke otomatis.
func next_mode() -> void:
	if automatic:
		automatic = false
		level = Level.HIGH
	elif level == Level.LOW:
		automatic = true
		_time = 0.0
		_frames = 0
		_good_time = 0.0
	else:
		level = (level + 1) as Level


func label() -> String:
	return "%s%s" % ["otomatis, " if automatic else "", NAMES[level]]
