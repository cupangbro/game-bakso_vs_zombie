extends Control
## Lapisan 2D: status, nama, bar HP, angka damage. Digambar sekaligus agar ringan.
## Area aman: 9% atas dan 24% bawah layar dikosongkan dari informasi penting karena
## tertutup antarmuka TikTok LIVE. Ukuran pastinya masih harus diukur di HP.

const Config := preload("res://core/config.gd")
const GameSim := preload("res://core/game_sim.gd")
const Unit := preload("res://core/unit.gd")
const WorldView := preload("res://view/world_view.gd")

const SAFE_TOP := 175.0
const SAFE_BOTTOM := 1400.0
const INK := Color(0.13, 0.11, 0.1)
const CREAM := Color(1.0, 0.97, 0.88)
const TIER_COLORS: Array[Color] = [Color.WHITE, Color(0.68, 0.86, 1.0), Color(0.7, 1.0, 0.6)]
const NUMBER_AGE := 0.9 # detik
const NUMBER_RISE := 70.0 # piksel per detik
## Batas bawah panel atas; angka damage tidak boleh naik ke baliknya.
const PANEL_BOTTOM := SAFE_TOP + 322.0

var sim: GameSim
var world: WorldView
var alpha := 0.0
var show_fps := false
## Tirai saat host menghentikan siaran.
var curtain := false

var _font: Font
var _numbers: Array[Dictionary] = []
var _feed: Array[Dictionary] = []
var _boss_boxes := {}
var _taken: Array[Rect2] = []
var _banner := ""
var _banner_age := 99.0


func setup(game: GameSim, view: WorldView) -> void:
	sim = game
	world = view
	_font = ThemeDB.fallback_font
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func handle_fx(item: Dictionary) -> void:
	match item.type:
		"hit":
			_add_number(item, 34, Color.WHITE)
		"throw_hit":
			_add_number(item, 56, Color(1.0, 0.85, 0.25))
		"joined":
			_add_feed("%s pesan bakso" % item.name)
		"comment":
			_add_feed("%s: %s" % [item.name, _shorten(item.text)])
		"evolve":
			_add_feed("%s naik jadi %s!" % [item.name, Config.TIERS[item.tier - 1].name])
		"gift":
			_add_feed("Terima kasih, %s!" % item.name)
		"shield":
			_add_feed("%s dapat perisai 3 detik!" % item.name)
		"notice":
			_add_feed(item.text)
		"retire":
			_add_feed("%s istirahat, ketik \"serang\" untuk maju lagi" % item.name)
		"returned":
			_add_feed("%s maju lagi!" % item.name)
		"soldier_down":
			_add_feed("%s gugur, bisa pesan lagi" % item.name)
		"troll":
			_show_banner("Giant Troll datang!")
		"wave_won":
			_show_banner("Gelombang %d menang!" % item.wave)
		"phase":
			match item.phase:
				GameSim.Phase.UNDER_ATTACK:
					if sim.wall_hp == Config.WALL_HP:
						_show_banner("Gelombang %d datang!" % sim.wave_number)
				GameSim.Phase.COLLAPSED:
					_show_banner("Kampung runtuh! Mengungsi!")
				GameSim.Phase.REBUILD:
					_show_banner("Aman! Ayo bangun lagi!")


## Komentar harus muat satu baris di panel bawah.
func _shorten(text: String) -> String:
	return text if text.length() <= 40 else text.left(39) + "…"


## Setelah host memblokir seseorang, namanya tidak boleh tertinggal di kabar terakhir.
func clear_feed() -> void:
	_feed.clear()


func _show_banner(text: String) -> void:
	_banner = text
	_banner_age = 0.0


func _add_feed(text: String) -> void:
	# Pesan yang sama tidak diulang selama masih tampil, misalnya "Antrean penuh" saat ramai.
	if _feed.any(func(entry: Dictionary) -> bool: return entry.text == text):
		return
	_feed.push_front({"text": text, "age": 0.0})
	if _feed.size() > 3:
		_feed.pop_back()


## Damage dalam 0,3 detik di titik yang berdekatan digabung menjadi satu angka.
## Damage ke troll dikumpulkan lebih lama dan ditulis di samping namanya.
func _add_number(item: Dictionary, font_size: int, color: Color) -> void:
	var at: Vector2 = item.pos
	var amount: int = item.amount
	var boss: Unit = item.target if item.target.is_troll else null
	for number in _numbers:
		if boss != null and number.boss == boss and number.age < 0.8:
			number.amount += amount
			number.color = color if font_size > 50 else number.color
			return
		if boss != null or number.boss != null:
			continue
		if number.size == font_size and number.age < 0.3 and number.pos.distance_to(at) < 1.6:
			number.amount += amount
			return
	if _numbers.size() < 30:
		_numbers.append({"pos": at, "amount": amount, "size": font_size, "color": color, "age": 0.0, "boss": boss})


func refresh(tick_alpha: float, delta: float) -> void:
	alpha = tick_alpha
	_banner_age += delta
	for list in [_numbers, _feed]:
		for i in range(list.size() - 1, -1, -1):
			list[i].age += delta
			if list[i].age > (NUMBER_AGE if list == _numbers else 6.0):
				list.remove_at(i)
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	_place_boss_boxes()
	_draw_units()
	_draw_numbers()
	_draw_trolls()
	_draw_status()
	_draw_feed()
	if curtain:
		draw_rect(Rect2(0, 0, 1080, 1920), Color(0.1, 0.22, 0.2))
		_text_center("Istirahat sebentar", Vector2(540, 900), 90, Color(1.0, 0.9, 0.35), 18)
		_text_center("Warung buka lagi nanti", Vector2(540, 990), 48, CREAM, 10)
		return
	if _banner_age < 2.6:
		var pop := minf(1.0, _banner_age * 5.0)
		_text_center(_banner, Vector2(540, 610), int(74 * pop) + 1, Color(1.0, 0.9, 0.35), 18)


## Ruang nama dan bar troll dipesan lebih dulu, sebelum label pemain.
func _place_boss_boxes() -> void:
	_boss_boxes.clear()
	for zombie in sim.zombies:
		if not zombie.is_troll or zombie.hp <= 0:
			continue
		var at := _screen(zombie, 6.4)
		var box := Rect2(at.x - 131, maxf(at.y, PANEL_BOTTOM), 262, 64)
		for other in _boss_boxes.values():
			if other.intersects(box):
				box.position.y = other.end.y + 6
		_boss_boxes[zombie.id] = box


func _draw_units() -> void:
	var taken := _taken
	taken.assign(_boss_boxes.values())
	for zombie in sim.zombies:
		if zombie.is_troll:
			continue
		if zombie.hp < zombie.max_hp and zombie.hp > 0:
			var at := _screen(zombie, 2.35)
			_bar(Rect2(at.x - 22, at.y + 14, 44, 6), float(zombie.hp) / zombie.max_hp, Color(0.95, 0.35, 0.3))
	# Yang terdekat ke kamera mendapat nama lebih dulu; nama yang bertumpuk dilewati.
	var people := sim.soldiers + sim.customers
	# Pengirim gift yang sedang bermutasi didahulukan, lalu prajurit yang berperisai.
	people.sort_custom(func(a: Unit, b: Unit) -> bool:
		if (a.gift_timer > 0.0) != (b.gift_timer > 0.0):
			return a.gift_timer > 0.0
		if (sim.shield_ticks_left(a) > 0) != (sim.shield_ticks_left(b) > 0):
			return sim.shield_ticks_left(a) > 0
		if (a.state == Unit.State.RETIRING) != (b.state == Unit.State.RETIRING):
			return a.state == Unit.State.RETIRING
		return a.pos.y > b.pos.y)
	for unit in people:
		if unit.is_soldier() and unit.hp < unit.max_hp:
			var at := _screen(unit, 2.35)
			var bar := Rect2(at.x - 32, at.y, 64, 9)
			if not _boss_boxes.values().any(func(box: Rect2) -> bool: return box.intersects(bar)):
				_bar(bar, float(unit.hp) / unit.max_hp, Color(0.35, 0.85, 0.4))
	var labels: Array[Dictionary] = []
	for unit in people:
		var lift := sin((1.0 - unit.gift_timer / Config.MUTATE_TIME) * PI) * 2.2 if unit.gift_timer > 0.0 else 0.0
		var at := _screen(unit, 2.35 + lift)
		var width := _font.get_string_size(unit.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var shielded := sim.shield_ticks_left(unit) > 0
		if shielded:
			# Label pemain berperisai turun ke bawah info troll, bukan disembunyikan.
			for box: Rect2 in _boss_boxes.values():
				if box.intersects(Rect2(at.x - 95, at.y - 72, 190, 72)):
					at.y = box.end.y + 74
		var rect := Rect2(at.x - width / 2 - 5, at.y - 38, width + 10, 36)
		var free := true
		for other in taken:
			if other.intersects(rect):
				free = false
				break
		if free:
			taken.append(rect)
			var color: Color = Color(1.0, 0.87, 0.4) if unit.gift_look else TIER_COLORS[unit.tier - 1]
			_outlined(unit.display_name, Vector2(rect.position.x + 5, at.y - 9), 30, color, 9)
			if shielded:
				_draw_shield_status(unit, Vector2(at.x, rect.position.y), taken)
			elif unit.state == Unit.State.RETIRING:
				_draw_tag("Ketik \"serang\"!", Vector2(at.x, rect.position.y), 26, Color(1.0, 0.9, 0.35), taken)
			elif unit.state == Unit.State.FIGHTING:
				labels.append({"unit": unit, "at": Vector2(at.x, rect.position.y)})
	# Progres dan jeda setelah semua nama, supaya tidak menghalangi nama orang lain.
	for label in labels:
		_draw_shield_status(label.unit, label.at, taken)


## Satu baris kecil di atas nama: progres like, perisai aktif, atau masa tunggu.
func _draw_shield_status(unit: Unit, at: Vector2, taken: Array[Rect2]) -> void:
	var text := "%d/%d like" % [unit.shield_likes, Config.SHIELD_LIKES]
	var color := Color(0.85, 0.95, 1.0)
	var font_size := 24
	var cooldown := sim.shield_cooldown_ticks(unit.user_id)
	if sim.shield_ticks_left(unit) > 0:
		text = "Perisai %d dtk" % ceili(sim.shield_ticks_left(unit) * Config.TICK)
		color = Color(0.45, 0.9, 1.0)
		font_size = 30
	elif cooldown > 0:
		text = "Jeda %d dtk" % ceili(cooldown * Config.TICK)
		color = Color(0.8, 0.8, 0.8)
	_draw_tag(text, at, font_size, color, taken)


func _draw_tag(text: String, at: Vector2, font_size: int, color: Color, taken: Array[Rect2]) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var rect := Rect2(at.x - width / 2 - 3, at.y - font_size, width + 6, font_size)
	for other in taken:
		if other.intersects(rect):
			return
	taken.append(rect)
	_text_center(text, at - Vector2(0, 4), font_size, color, 8)


## Troll digambar terakhir supaya bar dan namanya tidak tertutup nama prajurit.
func _draw_trolls() -> void:
	for zombie in sim.zombies:
		if _boss_boxes.has(zombie.id):
			var box: Rect2 = _boss_boxes[zombie.id]
			_outlined("Grumblok", Vector2(box.position.x + 6, box.position.y + 34), 36, Color(0.9, 0.75, 1.0), 12)
			_bar(Rect2(box.position.x + 6, box.end.y - 20, 250, 16), float(zombie.hp) / zombie.max_hp, Color(0.66, 0.36, 0.86))


func _draw_numbers() -> void:
	var fresh: Array[Dictionary] = []
	for number in _numbers:
		if number.boss != null:
			if not _boss_boxes.has(number.boss.id):
				continue
			var box: Rect2 = _boss_boxes[number.boss.id]
			_text_right("-%d" % number.amount, Vector2(box.end.x - 6, box.position.y + 34), 36, number.color, 10)
			continue
		if not number.has("place"):
			fresh.append(number)
			continue
		_taken.append(_number_rect(number))
	# Yang sudah tampil tetap di tempatnya; yang baru mencari ruang kosong di sekitarnya.
	for number in fresh:
		number.place = _free_place(number)
		_taken.append(_number_rect(number))
	for number in _numbers:
		if number.boss != null:
			continue
		var color: Color = number.color
		color.a = clampf(2.2 - number.age * 2.4, 0, 1)
		var rect := _number_rect(number)
		_text_center("-%d" % number.amount, Vector2(rect.get_center().x, rect.end.y), number.size, color, 12)


## Semua angka naik dengan kecepatan sama, jadi jarak antarangka tidak berubah setelah ditempatkan.
func _number_rect(number: Dictionary) -> Rect2:
	var width: float = number.size * 2.0
	return Rect2(number.place.x - width / 2, number.place.y - number.size - number.age * NUMBER_RISE, width, number.size)


func _free_place(number: Dictionary) -> Vector2:
	var at := world.camera.unproject_position(Vector3(number.pos.x, 2.0, number.pos.y)) - Vector2(0, 40)
	var width: float = number.size * 2.0
	var travel := NUMBER_AGE * NUMBER_RISE
	at.y = maxf(at.y, PANEL_BOTTOM + number.size + travel)
	for offset in [Vector2.ZERO, Vector2(0, -34), Vector2(0, -68), Vector2(width, 0), Vector2(-width, 0),
			Vector2(width, -40), Vector2(-width, -40), Vector2(0, 50), Vector2(width * 2, 0), Vector2(-width * 2, 0)]:
		var place: Vector2 = at + offset
		var rect := Rect2(place.x - width / 2, place.y - number.size, width, number.size)
		# Seluruh jalur naiknya tidak boleh melewati panel atas atau bar troll.
		var path := Rect2(rect.position - Vector2(0, travel), rect.size + Vector2(0, travel))
		if path.position.y < PANEL_BOTTOM or rect.position.x < 0 or rect.end.x > 1080 \
				or _boss_boxes.values().any(func(box: Rect2) -> bool: return box.intersects(path)) \
				or _taken.any(func(other: Rect2) -> bool: return other.intersects(rect)):
			continue
		return place
	return at


func _draw_status() -> void:
	var y := SAFE_TOP
	draw_style_box(_panel(), Rect2(30, y, 1020, 196))
	var title := "Gelombang %d" % sim.wave_number
	if not sim.waves_enabled:
		title = "Uji tampilan"
	else:
		title += " (%s)" % sim.wave_label()
		if sim.difficulty.percent > 100:
			title += " %d%%" % sim.difficulty.percent
	_text(title, Vector2(56, y + 52), 42, INK)
	_text_right(_phase_text(), Vector2(1024, y + 50), 34, Color(0.7, 0.2, 0.12) if sim.phase in [1, 2, 3, 4] else Color(0.12, 0.42, 0.25))
	var ratio := float(sim.wall_hp) / Config.WALL_HP
	var wall_color := Color(0.3, 0.72, 0.38) if ratio > 0.3 else Color(0.88, 0.28, 0.2)
	_bar(Rect2(56, y + 72, 968, 44), ratio, wall_color)
	_text_center("Tembok %d / %d" % [sim.wall_hp, Config.WALL_HP], Vector2(540, y + 106), 32, Color.WHITE, 8)
	var enemies := sim.enemies_left()
	_text("Prajurit %d" % sim.soldiers.size(), Vector2(56, y + 164), 34, INK)
	_text_center("Zombie %d" % enemies, Vector2(540, y + 164), 34, INK, 0)
	_text_right("Antre %d" % (sim.pending.size() + sim.customers.size() + sim.returning.size()), Vector2(1024, y + 164), 34, INK)

	# Tenaga kakek: total like, cadangan damage, dan sisa menuju kredit berikutnya terpisah.
	var engine := sim.like_engine
	var resting := sim.grandpas_resting()
	draw_style_box(_panel(), Rect2(30, y + 208, 1020, 108 if resting else 62))
	_text("Like %s" % _thousands(engine.accepted_likes), Vector2(56, y + 250), 30, INK)
	_text_center("Cadangan kakek %s" % _thousands(engine.reserve), Vector2(540, y + 250), 30, INK, 0)
	_text_right("Kredit baru %d/%d" % [engine.remainder, Config.LIKES_PER_CREDIT], Vector2(1024, y + 250), 30, INK)
	if resting:
		_text_center("Kakek istirahat. Like tetap dihitung, tenaga disimpan!", Vector2(540, y + 296), 32, Color(0.7, 0.2, 0.12), 0)
	if show_fps:
		_outlined("%d FPS" % Engine.get_frames_per_second(), Vector2(40, y + 366), 30, Color.WHITE, 8)


func _phase_text() -> String:
	if sim.phase == GameSim.Phase.NORMAL and sim.waves_enabled:
		var wait := (Config.FIRST_WAVE_DELAY if sim.wave_number == 1 else Config.WAVE_REST) - sim.phase_time
		return "Zombie datang %d dtk lagi" % maxi(0, ceili(wait))
	return GameSim.PHASE_NAMES[sim.phase]


func _draw_feed() -> void:
	var y := SAFE_BOTTOM
	if sim.is_village_open() and not sim.resting.is_empty():
		_draw_resting_notice(y + 152)
	draw_style_box(_panel(), Rect2(30, y, 1020, 144))
	var hint := "Tulis \"bakso\" untuk ikut, tap layar untuk bantu kakek"
	if not sim.is_village_open():
		hint = "Tulis \"bakso\", pesananmu dilayani saat warung buka"
	_text_center(hint, Vector2(540, y + 44), 34, INK, 0)
	# Dua kabar terakhir, supaya ucapan gift tidak tertutup status antrean.
	for i in mini(2, _feed.size()):
		var color := Color(0.62, 0.25, 0.1, clampf(6.0 - _feed[i].age, 0, 1))
		_text_center(_feed[i].text, Vector2(540, y + 88 + i * 40), 32, color, 0)


## Pemberitahuan tetap selama ada yang istirahat, karena kabar biasa cepat tergeser saat ramai.
func _draw_resting_notice(y: float) -> void:
	var names: Array[String] = []
	for entry in sim.resting.values().slice(-3):
		names.push_front(entry.name)
	var more := sim.resting.size() - names.size()
	var box := _panel()
	box.bg_color = Color(1.0, 0.83, 0.3, 0.96)
	draw_style_box(box, Rect2(30, y, 1020, 104))
	_text_center("Istirahat? Ketik \"serang\" untuk maju lagi!", Vector2(540, y + 44), 38, INK, 0)
	_text_center(", ".join(names) + (" dan %d lainnya" % more if more > 0 else ""), Vector2(540, y + 86), 30, Color(0.5, 0.2, 0.08), 0)


func _screen(unit: Unit, height: float) -> Vector2:
	return world.camera.unproject_position(world.unit_world_position(unit, alpha) + Vector3.UP * height)


## 499700 menjadi "499.700".
func _thousands(value: int) -> String:
	var digits := str(value)
	var result := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			result += "."
		result += digits[i]
	return result


func _panel() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(CREAM, 0.92)
	box.set_corner_radius_all(18)
	return box


func _bar(rect: Rect2, ratio: float, color: Color) -> void:
	draw_rect(rect.grow(3), Color(0.12, 0.1, 0.1, 0.85))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ratio, 0, 1), rect.size.y)), color)


func _text(text: String, at: Vector2, font_size: int, color: Color) -> void:
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _text_right(text: String, at: Vector2, font_size: int, color: Color, outline := 0) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_outlined(text, at - Vector2(width, 0), font_size, color, outline)


func _text_center(text: String, at: Vector2, font_size: int, color: Color, outline: int) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_outlined(text, at - Vector2(width / 2, 0), font_size, color, outline)


func _outlined(text: String, at: Vector2, font_size: int, color: Color, outline: int) -> void:
	if outline > 0:
		draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, Color(INK, color.a))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
