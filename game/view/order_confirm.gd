extends RefCounted
## Konfirmasi "masuk antrean" dengan nama, dipisah dari kabar lain supaya tidak tergeser.
## Target: setiap nama tampil paling lama 3 detik setelah pesanan diterima (GDD §7).
## Nama dibagi per halaman; yang tidak sempat tampil dihitung dan disebut jumlahnya.

## Lebih pendek dari 3 detik, karena pesanan bisa menunggu satu tick sebelum sampai ke sini.
const DEADLINE := 2.8
const READ_TIME := 0.9
const KEEP_TIME := 3.0
## Pesanan yang datang tepat setelah halaman muncul masih boleh ikut di halaman itu.
const JOIN_WINDOW := 0.3
const MAX_ROWS := 3

## Halaman yang tampil: {user_id, name}.
var page: Array[Dictionary] = []
## Jumlah yang masuk antrean tetapi namanya tidak sempat tampil, untuk halaman ini dan total.
var skipped := 0
var total_skipped := 0

var _waiting: Array[Dictionary] = []
var _page_age := 0.0
## Sejak nama terakhir masuk ke halaman, supaya nama itu pun sempat dibaca.
var _read_age := 0.0


func add(user_id: String, safe_name: String) -> void:
	_waiting.append({"user_id": user_id, "name": safe_name, "age": 0.0})


func clear() -> void:
	page.clear()
	_waiting.clear()
	skipped = 0
	_page_age = 0.0


func is_showing() -> bool:
	return not page.is_empty()


## `fits` menerima daftar nama dan menjawab apakah semuanya muat dalam satu halaman.
func advance(delta: float, fits: Callable) -> void:
	_page_age += delta
	_read_age += delta
	for entry in _waiting:
		entry.age += delta
	if not page.is_empty():
		if _page_age < JOIN_WINDOW:
			_fill(fits)
		if _read_age < READ_TIME or (_waiting.is_empty() and _read_age < KEEP_TIME):
			return
		page.clear()
		skipped = 0
	while not _waiting.is_empty() and _waiting[0].age > DEADLINE:
		_waiting.pop_front()
		skipped += 1
		total_skipped += 1
	_page_age = 0.0
	_fill(fits)


func _fill(fits: Callable) -> void:
	while not _waiting.is_empty() and fits.call(page + [_waiting[0]]):
		page.append(_waiting.pop_front())
		_read_age = 0.0
