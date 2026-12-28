extends Node
## Mengucapkan kalimat narator dengan suara bawaan sistem operasi, jadi gratis dan tanpa layanan luar.
## Suara ini keluar lewat audio sistem, bukan bus audio Godot; OBS harus menangkap audio desktop.

const Config := preload("res://core/config.gd")
const Narrator := preload("res://core/narrator.gd")

var narrator: Narrator
var last_line := ""

var _voice := ""
var _voice_name := ""
var _next_id := 1
var _busy := 0.0


func _ready() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	# Hanya suara Indonesia. Suara Inggris membaca kalimat Indonesia dengan keliru.
	for voice in DisplayServer.tts_get_voices():
		if str(voice.language).to_lower().begins_with("id"):
			_voice = voice.id
			_voice_name = voice.name
			return


func status() -> String:
	if _voice.is_empty():
		return "suara Indonesia tidak ditemukan, narator hanya teks"
	return "suara %s" % _voice_name


func speaking() -> bool:
	return _busy > 0.0


func advance(delta: float) -> void:
	if _busy > 0.0:
		_busy -= delta
		if _busy <= 0.0:
			_stop_voice() # melewati batas waktu
		elif not _voice.is_empty() and _busy < Config.NARRATOR_TIMEOUT - 0.5 and not DisplayServer.tts_is_speaking():
			_busy = 0.0
	var line := narrator.advance(delta, speaking())
	if line.is_empty():
		return
	last_line = line
	if _voice.is_empty():
		_busy = 1.0 + line.length() * 0.06 # perkiraan, supaya urutan teks tetap wajar
		return
	_busy = Config.NARRATOR_TIMEOUT
	DisplayServer.tts_speak(line, _voice, 80, 1.0, 1.0, _next_id, true)
	_next_id += 1


func stop() -> void:
	_busy = 0.0
	last_line = ""
	_stop_voice()


func _stop_voice() -> void:
	if not _voice.is_empty():
		DisplayServer.tts_stop()


func _exit_tree() -> void:
	_stop_voice()
