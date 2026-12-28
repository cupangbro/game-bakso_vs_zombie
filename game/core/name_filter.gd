extends RefCounted
## Saringan nama dan komentar untuk layar dan narator. Lapis pertama saja: daftar kata tidak
## pernah lengkap, jadi host tetap memegang tombol bisu dan blokir.

const MAX_LENGTH := 14
const MAX_COMMENT := 80
## Dicari di dalam setiap kata, jadi hanya kata yang tidak menjadi bagian dari kata wajar.
const BLOCKED: Array[String] = [
	"anjing", "bangsat", "kontol", "memek", "ngentot", "jancok", "bajingan", "pelacur", "lonte", "bokep",
	"telanjang", "judi", "slot", "gacor", "togel", "maxwin", "casino", "kasino", "bunuh", "perkosa",
	"http", "dotcom", "whatsapp", "telegram", "fuck", "nigger", "porn",
]
## Hanya diblokir sebagai kata utuh, karena juga bagian dari kata wajar (asuransi, bekasi, teman).
const BLOCKED_WORDS: Array[String] = [
	"asu", "tai", "babi", "monyet", "goblok", "tolol", "bego", "idiot", "cina", "kafir", "sex", "seks",
	"ngewe", "coli", "wa", "bom", "teroris", "shit", "bitch",
]
const LOOKALIKES := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i"}


static var _blocked_words := {}
static var _blocked_parts: RegEx


static func clean(raw: String, user_id: String) -> String:
	var result := _visible(raw).strip_edges()
	var compact := result.to_lower().replace(" ", "").replace(".", "").replace("_", "").replace("-", "")
	if compact.is_empty() or _digits(compact) >= 8 or compact.contains("www") or _has_blocked(result):
		return neutral(user_id)
	if result.length() > MAX_LENGTH:
		result = result.left(MAX_LENGTH - 1) + "…"
	return result


static func neutral(user_id: String) -> String:
	return "Pelanggan %03d" % (absi(user_id.hash()) % 1000)


## Komentar yang aman ditampilkan dan dibacakan, atau "" bila ditolak. Ditolak utuh, tidak
## disensor sebagian, supaya sisa kalimat tidak tetap menyinggung.
static func clean_comment(raw: String) -> String:
	var text := _visible(raw).strip_edges()
	if text.is_empty() or text.length() > MAX_COMMENT:
		return ""
	var lower := text.to_lower()
	# Tautan, akun lain, dan nomor yang bisa berupa telepon atau alamat.
	if lower.contains("www") or lower.contains("@") or lower.contains("/") or _digits(lower) >= 5 or _looks_like_link(lower):
		return ""
	if _has_blocked(text):
		return ""
	var result := ""
	for i in text.length():
		var letter := text[i]
		# Emoji dan simbol dilepas; huruf Latin, angka, dan tanda baca biasa tetap.
		if letter.to_lower() != letter.to_upper() or (letter >= "0" and letter <= "9") or letter in " .,!?'-":
			result += letter
		else:
			result += " "
	result = " ".join(result.split(" ", false))
	for i in result.length():
		if result[i].to_lower() != result[i].to_upper():
			return result
	return ""


static func _visible(raw: String) -> String:
	var result := ""
	for i in raw.length():
		var code := raw.unicode_at(i)
		var is_control := code < 32 or (code >= 127 and code < 160)
		var is_invisible := (code >= 0x200B and code <= 0x200F) or (code >= 0x202A and code <= 0x202E) \
				or (code >= 0x2060 and code <= 0x2069) or code == 0xFEFF
		if not is_control and not is_invisible:
			result += raw[i]
	return result


static func _digits(text: String) -> int:
	var count := 0
	for i in text.length():
		if text[i] >= "0" and text[i] <= "9":
			count += 1
	return count


## Titik di antara dua huruf tanpa spasi, seperti "situs.com".
static func _looks_like_link(lower: String) -> bool:
	for i in range(1, lower.length() - 1):
		if lower[i] == "." and lower[i - 1].to_upper() != lower[i - 1] and lower[i + 1].to_upper() != lower[i + 1]:
			return true
	return false


static func _has_blocked(text: String) -> bool:
	# Angka pengganti huruf dibaca sebagai huruf, huruf berulang dirapatkan, dan huruf yang
	# dipisah satu-satu digabung: "5l00ot" dan "s.l.o.t" sama-sama menjadi "slot". Kata utuh
	# tidak digabung, supaya "maju di depan" tidak terbaca sebagai "judi".
	var words: Array[String] = [""]
	var lower := text.to_lower()
	for i in lower.length():
		var letter: String = LOOKALIKES.get(lower[i], lower[i])
		if letter.to_upper() == letter:
			words.append("")
		else:
			words[-1] += letter
	var joined: Array[String] = []
	var single := ""
	for word in words:
		if word.length() == 1:
			single += word
		elif word.length() > 1:
			joined.append_array([single, word])
			single = ""
	joined.append(single)
	if _blocked_words.is_empty():
		_prepare()
	for word in joined:
		var squeezed := _squeeze(word)
		if _blocked_words.has(squeezed) or _blocked_parts.search(squeezed) != null:
			return true
	return false


static func _prepare() -> void:
	var parts: Array[String] = []
	for blocked in BLOCKED:
		parts.append(_squeeze(blocked))
	_blocked_parts = RegEx.create_from_string("|".join(parts))
	for blocked in BLOCKED_WORDS:
		_blocked_words[_squeeze(blocked)] = true


static func _squeeze(word: String) -> String:
	var result := ""
	for i in word.length():
		if not result.ends_with(word[i]):
			result += word[i]
	return result
