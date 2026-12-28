extends RefCounted
## Pengganti event TikTok LIVE untuk pengembangan lokal. Semua nama sintetis.
## Adapter LIVE nanti cukup menghasilkan bentuk event yang sama.

const NAMES: Array[String] = [
	"Akbar", "Sari", "Budi", "Wulan", "Joko", "Rina", "Dimas", "Putri", "Agus", "Lestari",
	"Bayu", "Intan", "Eko", "Mega", "Fajar", "Ayu", "Rizky", "Dewi", "Hendra", "Nisa",
	"Yoga", "Tika", "Andi", "Citra", "Galih", "Laras", "Surya", "Vina", "Teguh", "Maya",
]

const COMMENTS: Array[String] = [
	"semangat pasukan!", "baksonya kelihatan enak", "kakeknya lucu banget", "ayo tahan temboknya",
	"trollnya besar sekali", "halo dari Surabaya", "Pak Bakso jangan kabur ya", "gas terus!",
]
## Contoh yang harus ditolak saringan: promosi judi, tautan, nomor telepon, makian.
const BAD_COMMENTS: Array[String] = [
	"main sl0t gacor yuk", "cek situsku.com", "hubungi 0812 3456 7890", "dasar g0bl0k",
]

var _next_event := 1
var _next_user := 1


func new_viewer() -> Dictionary:
	var number := _next_user
	_next_user += 1
	var base := NAMES[(number - 1) % NAMES.size()]
	@warning_ignore("integer_division")
	var round_number := (number - 1) / NAMES.size()
	return {"user_id": "sim-user-%d" % number, "name": base if round_number == 0 else "%s %d" % [base, round_number + 1]}


func viewer(number: int) -> Dictionary:
	var saved := _next_user
	_next_user = number
	var result := new_viewer()
	_next_user = saved
	return result


func viewer_count() -> int:
	return _next_user - 1


func chat(person: Dictionary, text := "bakso 1") -> Dictionary:
	return _event("chat", person, 1, text)


func like(person: Dictionary, count: int) -> Dictionary:
	return _event("like", person, count)


## `gift_name` dari Config.GIFT_CATALOG; tanpa nama hanya efek visual.
func gift(person: Dictionary, gift_name := "", combo := "") -> Dictionary:
	var event := _event("gift", person, 1)
	event["gift"] = gift_name
	event["combo"] = combo
	return event


func _event(type: String, person: Dictionary, count: int, text := "") -> Dictionary:
	var event := {
		"id": "sim-event-%d" % _next_event, "type": type, "count": count, "text": text,
		"user_id": person.user_id, "name": person.name,
	}
	_next_event += 1
	return event
