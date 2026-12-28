extends Node
## Suara dari layanan Fish Audio (https://docs.fish.audio). Teks kalimat dikirim ke layanan itu.
## Kunci API disimpan di folder data aplikasi, di luar repo, dan tidak pernah ditulis ke log.

signal ready_to_play
signal failed

const SETTINGS := "user://narator.cfg"
## Versi gratis untuk uji coba. Untuk siaran, ganti "model" di narator.cfg menjadi "s3-pro" (berbayar).
const DEFAULT_MODEL := "s3-pro-free"
const TIMEOUT := 6.0
const CACHE_LINES := 40
const MAX_FAILURES := 3

var url := "https://api.fish.audio/v1/tts"
var api_key := ""
var voice_id := ""
var model := DEFAULT_MODEL
var problem := ""

var _request: HTTPRequest
var _player: AudioStreamPlayer
var _pending := ""
var _failures := 0
var _cache := {}


func _ready() -> void:
	_request = HTTPRequest.new()
	_request.timeout = TIMEOUT
	_request.request_completed.connect(_on_completed)
	add_child(_request)
	_player = AudioStreamPlayer.new()
	add_child(_player)


func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(SETTINGS) == OK:
		api_key = str(file.get_value("fish", "api_key", ""))
		voice_id = str(file.get_value("fish", "voice_id", ""))
		model = str(file.get_value("fish", "model", DEFAULT_MODEL))


## Kolom kunci yang kosong berarti kunci lama tetap dipakai.
func save_settings(new_key: String, new_voice: String) -> void:
	if not new_key.strip_edges().is_empty():
		api_key = new_key.strip_edges()
	voice_id = parse_voice_id(new_voice)
	reset()
	_cache.clear()
	var file := ConfigFile.new()
	file.set_value("fish", "api_key", api_key)
	file.set_value("fish", "voice_id", voice_id)
	file.set_value("fish", "model", model)
	file.save(SETTINGS)
	if OS.get_name() in ["macOS", "Linux"]:
		FileAccess.set_unix_permissions(SETTINGS, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)


## Menerima ID langsung atau tautan halaman suara seperti https://fish.audio/m/<id>/.
static func parse_voice_id(text: String) -> String:
	var pattern := RegEx.create_from_string("[0-9a-fA-F]{32}")
	var found := pattern.search(text)
	return found.get_string().to_lower() if found != null else ""


func reset() -> void:
	problem = ""
	_failures = 0


func usable() -> bool:
	return not api_key.is_empty() and not voice_id.is_empty() and problem.is_empty()


func speak(text: String) -> void:
	_pending = text
	if _cache.has(text):
		_play(_cache[text])
		return
	var headers := PackedStringArray(["Authorization: Bearer " + api_key, "Content-Type: application/json", "model: " + model])
	var body := JSON.stringify({"text": text, "reference_id": voice_id, "format": "mp3", "latency": "balanced"})
	if _request.request(url, headers, HTTPClient.METHOD_POST, body) != OK:
		_fail("tidak bisa mengirim permintaan", false)


func waiting() -> bool:
	return not _pending.is_empty()


func playing() -> bool:
	return _player.playing


func stop() -> void:
	_pending = ""
	_request.cancel_request()
	_player.stop()


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _pending.is_empty():
		return
	if result != HTTPRequest.RESULT_SUCCESS:
		_fail("tidak tersambung atau terlalu lambat", false)
	elif code == 401 or code == 403:
		_fail("kunci API ditolak", true)
	elif code == 402:
		_fail("saldo habis", true)
	elif code != 200:
		_fail("layanan menjawab kode %d" % code, false)
	else:
		var stream := AudioStreamMP3.new()
		stream.data = body
		if stream.get_length() <= 0.0:
			_fail("audio tidak terbaca", false)
			return
		_failures = 0
		if _cache.size() >= CACHE_LINES:
			_cache.erase(_cache.keys()[0])
		_cache[_pending] = stream
		_play(stream)


func _play(stream: AudioStreamMP3) -> void:
	_pending = ""
	_player.stream = stream
	_player.play()
	ready_to_play.emit()


## Gangguan sesaat memakai suara cadangan untuk satu kalimat. Setelah tiga kali berturut-turut,
## atau bila kunci dan saldo bermasalah, layanan tidak dicoba lagi sampai host menyimpan ulang.
func _fail(reason: String, permanent: bool) -> void:
	_pending = ""
	_failures += 1
	if permanent or _failures >= MAX_FAILURES:
		problem = reason
	failed.emit()
