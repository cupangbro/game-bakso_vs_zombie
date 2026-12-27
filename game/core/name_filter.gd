extends RefCounted
## Saringan nama sederhana untuk event sintetis P0. Bukan moderasi siap LIVE.

const MAX_LENGTH := 14
const BLOCKED: Array[String] = ["anjing", "bangsat", "kontol", "memek", "judi", "slot", "gacor", "http", "www"]


static func clean(raw: String, user_id: String) -> String:
	var result := ""
	for i in raw.length():
		var code := raw.unicode_at(i)
		var is_control := code < 32 or (code >= 127 and code < 160)
		var is_invisible := (code >= 0x200B and code <= 0x200F) or (code >= 0x202A and code <= 0x202E) \
				or (code >= 0x2060 and code <= 0x2069) or code == 0xFEFF
		if not is_control and not is_invisible:
			result += raw[i]
	result = result.strip_edges()
	var compact := result.to_lower().replace(" ", "").replace(".", "").replace("_", "").replace("-", "")
	var digits := 0
	for i in compact.length():
		if compact[i] >= "0" and compact[i] <= "9":
			digits += 1
	var unsafe := compact.is_empty() or digits >= 8
	for word in BLOCKED:
		if compact.contains(word):
			unsafe = true
	if unsafe:
		return "Pelanggan %03d" % (absi(user_id.hash()) % 1000)
	if result.length() > MAX_LENGTH:
		result = result.left(MAX_LENGTH - 1) + "…"
	return result
