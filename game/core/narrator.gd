extends RefCounted
## Memilih kalimat berikutnya untuk narator (GDD §12). Hanya teks; suara ada di view/voice.gd.
## Masukan sudah tersaring: nama lewat NameFilter.clean, komentar lewat NameFilter.clean_comment.

const Config := preload("res://core/config.gd")

enum Priority { ALERT, GIFT, STORY, ROUTINE }

var muted := false
var read_comments := true

var _time := 0.0
var _free_at := 0.0
var _routine_at := 0.0
var _rest_at := 0.0
var _queue: Array[Dictionary] = []
var _orders: Array[Dictionary] = []
var _user_spoken := {}


func alert(text: String) -> void:
	_add(Priority.ALERT, text, Config.NARRATOR_ALERT_AGE)


func gift(user_id: String, safe_name: String) -> void:
	# Tanpa nominal dan tanpa ajakan memberi lagi.
	if not _queue.any(func(line: Dictionary) -> bool: return line.priority == Priority.GIFT and line.user_id == user_id):
		_add(Priority.GIFT, "Terima kasih, Kak %s!" % safe_name, Config.NARRATOR_GIFT_AGE, user_id)


func story(text: String, user_id := "") -> void:
	_add(Priority.STORY, text, Config.NARRATOR_AGE, user_id)


## Pesanan dikumpulkan, lalu dibacakan sebagai satu kalimat supaya suara tidak tertinggal.
func order(user_id: String, safe_name: String) -> void:
	if muted or _spoke_recently(user_id):
		return
	_orders.append({"user_id": user_id, "name": safe_name, "until": _time + Config.NARRATOR_AGE})
	if _orders.size() > Config.MAX_PENDING:
		_orders.pop_front()


## Pengingat berkala, bukan per orang, supaya tidak menutupi kalimat lain saat ramai.
func rest(user_id: String, safe_name: String) -> void:
	if muted or _time < _rest_at:
		return
	_rest_at = _time + Config.NARRATOR_REST_GAP
	_add(Priority.STORY, "%s istirahat dulu. Yang sudah istirahat, ketik serang untuk maju lagi!" % safe_name, Config.NARRATOR_AGE, user_id)


func comment(user_id: String, safe_name: String, safe_text: String) -> void:
	if not read_comments or _spoke_recently(user_id):
		return
	for line in _queue:
		if line.user_id == user_id and line.priority == Priority.ROUTINE:
			return
	_add(Priority.ROUTINE, "%s bilang, %s" % [safe_name, safe_text], Config.NARRATOR_AGE, user_id)


func mute(value: bool) -> void:
	muted = value
	if muted:
		clear()


func clear() -> void:
	_queue.clear()
	_orders.clear()


## Dipakai saat host memblokir penonton: namanya tidak boleh terdengar lagi.
func forget(user_id: String) -> void:
	_queue = _queue.filter(func(line: Dictionary) -> bool: return line.user_id != user_id)
	_orders = _orders.filter(func(entry: Dictionary) -> bool: return entry.user_id != user_id)


func forget_comments() -> void:
	_queue = _queue.filter(func(line: Dictionary) -> bool: return line.priority != Priority.ROUTINE)


func waiting() -> int:
	return _queue.size() + mini(1, _orders.size())


## Dipanggil setiap frame dengan waktu nyata. Mengembalikan kalimat untuk diucapkan, atau "".
func advance(delta: float, speaking: bool) -> String:
	_time += delta
	_queue = _queue.filter(func(line: Dictionary) -> bool: return line.until > _time)
	_orders = _orders.filter(func(entry: Dictionary) -> bool: return entry.until > _time)
	if speaking:
		_free_at = _time + Config.NARRATOR_GAP
	if muted or speaking or _time < _free_at:
		return ""
	var best := -1
	for i in _queue.size():
		if best < 0 or _queue[i].priority < _queue[best].priority:
			best = i
	var routine_ready := _time >= _routine_at
	if best >= 0 and (_queue[best].priority < Priority.ROUTINE or (routine_ready and _orders.is_empty())):
		return _speak(_queue.pop_at(best))
	if not _orders.is_empty() and routine_ready:
		var line := {"priority": Priority.ROUTINE, "text": _order_text(), "user_id": ""}
		for entry in _orders.slice(0, 2):
			_user_spoken[entry.user_id] = _time
		_orders.clear()
		return _speak(line)
	return ""


func _speak(line: Dictionary) -> String:
	_free_at = _time + Config.NARRATOR_GAP
	if line.priority == Priority.ROUTINE:
		_routine_at = _time + Config.NARRATOR_ROUTINE_GAP
		if line.user_id != "":
			_user_spoken[line.user_id] = _time
	return line.text


func _order_text() -> String:
	if _orders.size() == 1:
		return "%s, satu bakso siap disajikan!" % _orders[0].name
	if _orders.size() == 2:
		return "%s dan %s pesan bakso!" % [_orders[0].name, _orders[1].name]
	return "%s, %s, dan %d teman lain pesan bakso!" % [_orders[0].name, _orders[1].name, _orders.size() - 2]


func _spoke_recently(user_id: String) -> bool:
	if _user_spoken.size() > Config.MAX_PENDING:
		for id in _user_spoken.keys():
			if _time - _user_spoken[id] >= Config.NARRATOR_USER_GAP:
				_user_spoken.erase(id)
	return _user_spoken.has(user_id) and _time - _user_spoken[user_id] < Config.NARRATOR_USER_GAP


func _add(priority: Priority, text: String, age: float, user_id := "") -> void:
	if muted:
		return
	if _queue.size() >= Config.NARRATOR_QUEUE:
		# Buang yang paling tidak penting dan paling lama; kalau semua lebih penting, abaikan yang baru.
		var worst := 0
		for i in _queue.size():
			if _queue[i].priority > _queue[worst].priority:
				worst = i
		if _queue[worst].priority < priority:
			return
		_queue.remove_at(worst)
	_queue.append({"priority": priority, "text": text, "until": _time + age, "user_id": user_id})
