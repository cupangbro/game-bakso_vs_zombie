extends Node
## Mengucapkan kalimat narator: Fish Audio bila sudah diatur, selain itu suara Indonesia bawaan sistem.
## Suara sistem keluar lewat audio desktop, bukan bus audio Godot.

const Config := preload("res://core/config.gd")
const FishTts := preload("res://view/fish_tts.gd")
const Narrator := preload("res://core/narrator.gd")

var narrator: Narrator
var fish: FishTts
var last_line := ""

var _voice := ""
var _voice_name := ""
var _next_id := 1
var _busy := 0.0
var _on_fish := false


func _ready() -> void:
	fish = FishTts.new()
	add_child(fish)
	fish.failed.connect(_on_fish_failed)
	fish.ready_to_play.connect(func() -> void: _busy = Config.NARRATOR_TIMEOUT)
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	# Hanya suara Indonesia. Suara Inggris membaca kalimat Indonesia dengan keliru.
	for voice in DisplayServer.tts_get_voices():
		if str(voice.language).to_lower().begins_with("id"):
			_voice = voice.id
			_voice_name = voice.name
			return


func status() -> String:
	var backup := "suara %s" % _voice_name if not _voice.is_empty() else "hanya teks"
	if fish.usable():
		return "Fish Audio"
	if not fish.problem.is_empty():
		return "Fish Audio %s, memakai %s" % [fish.problem, backup]
	return backup


func speaking() -> bool:
	return _busy > 0.0


func advance(delta: float, may_start := true) -> void:
	if _busy > 0.0:
		_busy -= delta
		if _busy <= 0.0:
			_stop_voice() # melewati batas waktu
		elif _busy < Config.NARRATOR_TIMEOUT - 0.5 and _finished():
			_busy = 0.0
	if not may_start:
		return
	var line := narrator.advance(delta, speaking())
	if not line.is_empty():
		say(line)


func say(line: String) -> void:
	last_line = line
	_on_fish = fish.usable()
	if _on_fish:
		# Waktu menunggu jawaban; saat audio mulai, batas waktunya dihitung ulang.
		_busy = Config.NARRATOR_TIMEOUT
		fish.speak(line)
	else:
		_say_with_system(line)


func _finished() -> bool:
	if _on_fish:
		return not fish.waiting() and not fish.playing()
	return not _voice.is_empty() and not DisplayServer.tts_is_speaking()


func _on_fish_failed() -> void:
	_say_with_system(last_line)


func _say_with_system(line: String) -> void:
	_on_fish = false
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
	fish.stop()
	if not _voice.is_empty():
		DisplayServer.tts_stop()


func _exit_tree() -> void:
	if not _voice.is_empty():
		DisplayServer.tts_stop()
