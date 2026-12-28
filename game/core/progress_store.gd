extends RefCounted
## Menyimpan progres ke satu berkas JSON (GDD §19). Ditulis ke berkas sementara lalu diganti namanya,
## dan versi sebelumnya disimpan, supaya mati mendadak tidak merusak progres.

const VERSION := 1
const RETENTION_DAYS := 90
const DAY := 86400

var path: String
## Keterangan untuk panel host.
var status := "belum tersimpan"

var _task := -1


func _init(file_path: String) -> void:
	path = file_path


## Mengembalikan data terakhir yang utuh, atau {} bila belum ada.
func load_data(now: int) -> Dictionary:
	var broken := false
	for candidate: String in [path, path + ".bak"]:
		var data := _read(candidate)
		if data.is_empty():
			# Disisihkan untuk diperiksa. Kalau dibiarkan, penyimpanan berikutnya akan menimpa
			# cadangan yang masih baik dengan berkas rusak ini.
			if candidate == path and FileAccess.file_exists(path):
				broken = true
				DirAccess.rename_absolute(_absolute(path), _absolute(path + ".rusak"))
			continue
		for user_id: String in data.profiles.keys():
			if now - data.profiles[user_id].seen > RETENTION_DAYS * DAY:
				data.profiles.erase(user_id)
		status = "dipulihkan%s, %d penonton" % [" dari cadangan" if candidate != path else "", data.profiles.size()]
		return data
	if broken:
		status = "berkas lama rusak, mulai dari awal"
	return {}


## Menulis di thread lain supaya permainan tidak tersendat. `data` tidak boleh diubah setelahnya.
func save_later(data: Dictionary) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return # yang sebelumnya masih ditulis; simpan berikutnya menyusul
		finish()
	_task = WorkerThreadPool.add_task(_write.bind(data))


func save_now(data: Dictionary) -> void:
	finish()
	_write(data)


func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func erase() -> void:
	finish()
	for suffix: String in ["", ".bak", ".tmp", ".rusak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(_absolute(path + suffix))
	status = "progres dihapus"


func _write(data: Dictionary) -> void:
	data["version"] = VERSION
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		status = "gagal menyimpan"
		return
	var text := JSON.stringify(data)
	file.store_string(text)
	var error := file.get_error()
	file.close()
	# Dibaca ulang sebelum menggantikan yang lama, misalnya bila disk penuh.
	if error != OK or FileAccess.get_file_as_string(path + ".tmp") != text:
		status = "gagal menyimpan"
		return
	if FileAccess.file_exists(path) and DirAccess.rename_absolute(_absolute(path), _absolute(path + ".bak")) != OK:
		status = "gagal menyimpan"
		return
	if DirAccess.rename_absolute(_absolute(path + ".tmp"), _absolute(path)) != OK:
		status = "gagal menyimpan"
		return
	status = "tersimpan, %d penonton" % (data.profiles as Dictionary).size()


func _read(from: String) -> Dictionary:
	if not FileAccess.file_exists(from):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(from)) != OK or not parser.data is Dictionary:
		return {}
	return _checked(parser.data)


## Berkas bisa rusak atau disunting orang, jadi setiap nilai diperiksa dan angka dikembalikan ke int.
func _checked(raw: Dictionary) -> Dictionary:
	if raw.get("version") != VERSION or not raw.get("profiles") is Dictionary or not raw.get("village") is Dictionary:
		return {}
	var profiles := {}
	for user_id: String in raw.profiles:
		var profile: Variant = raw.profiles[user_id]
		if not profile is Dictionary or not profile.get("name") is String:
			continue
		profiles[user_id] = {"name": profile.name}
		for key: String in ["xp", "bowls", "waves", "seen"]:
			profiles[user_id][key] = _whole(profile, key)
	var village := {}
	for key: String in ["wave_number", "difficulty", "wall_hp", "rebirths", "best_wave", "kills",
			"accepted_likes", "remainder", "reserve", "applied_total"]:
		village[key] = _whole(raw.village, key)
	var blocked := {}
	if raw.get("blocked") is Dictionary:
		for user_id: String in raw.blocked:
			blocked[user_id] = true
	return {"profiles": profiles, "village": village, "blocked": blocked}


func _whole(from: Dictionary, key: String) -> int:
	var value: Variant = from.get(key, 0)
	return maxi(0, int(value)) if value is float or value is int else 0


func _absolute(file_path: String) -> String:
	return ProjectSettings.globalize_path(file_path)
