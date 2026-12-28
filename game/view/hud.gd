extends Control
## Lapisan 2D: status, nama, bar HP, angka damage. Digambar sekaligus agar ringan.
## Area aman: 9% atas dan 24% bawah layar dikosongkan dari informasi penting karena
## tertutup antarmuka TikTok LIVE. Ukuran pastinya masih harus diukur di HP.

const Config := preload("res://core/config.gd")
const GameSim := preload("res://core/game_sim.gd")
const Unit := preload("res://core/unit.gd")
const OrderConfirm := preload("res://view/order_confirm.gd")
const WorldView := preload("res://view/world_view.gd")

const SAFE_TOP := 175.0
const SAFE_BOTTOM := 1459.0 # 24% bawah tertutup antarmuka TikTok LIVE
const FEED_TOP := SAFE_BOTTOM - 140.0
## Di atas jumlah ini nama digilir, supaya yang tampil tetap terbaca.
const CROWD := 36
const CROWD_NAMES := 14
const CROWD_NAME_TIME := 4.0
const BANNER_BOX := Rect2(90, 512, 900, 92)
const CONFIRM_FONT := 34
const CONFIRM_ROW := 44.0
const CONFIRM_GAP := 34.0
const INK := Color(0.13, 0.11, 0.1)
const CREAM := Color(1.0, 0.97, 0.88)
const TIER_COLORS: Array[Color] = [Color.WHITE, Color(0.68, 0.86, 1.0), Color(0.7, 1.0, 0.6)]
const NUMBER_AGE := 0.9 # detik
const SLAM_TIME := 0.8
const NUMBER_RISE := 70.0 # piksel per detik
## Batas bawah panel atas; angka damage tidak boleh naik ke baliknya.
const PANEL_BOTTOM := SAFE_TOP + 322.0

var sim: GameSim
var world: WorldView
var alpha := 0.0
var show_fps := false
## Tirai saat host menghentikan siaran.
var curtain := false
var confirm := OrderConfirm.new()

var _font: Font
var _numbers: Array[Dictionary] = []
var _feed: Array[Dictionary] = []
## ID prajurit yang namanya tampil pada frame sebelumnya. Didahulukan supaya nama tidak berkedip.
var _named_before := {}
var _slams: Array[Dictionary] = []
var _boss_boxes := {}
var _taken: Array[Rect2] = []
var _banner := ""
var _banner_age := 99.0
var _banner_y := 584.0
var _retire_boxes: Array[Dictionary] = []
var _widths := {}
var _panel_style: StyleBoxFlat
var _notice_style: StyleBoxFlat
var _confirm_style: StyleBoxFlat


func setup(game: GameSim, view: WorldView) -> void:
	sim = game
	world = view
	_font = ThemeDB.fallback_font
	_panel_style = _rounded(Color(CREAM, 0.92))
	_notice_style = _rounded(Color(1.0, 0.83, 0.3, 0.96))
	_confirm_style = _rounded(Color(0.1, 0.42, 0.27, 0.96))
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func handle_fx(item: Dictionary) -> void:
	match item.type:
		"hit":
			_add_number(item, 34, Color.WHITE)
		"throw_hit":
			_add_number(item, 56, Color(1.0, 0.85, 0.25))
		"joined":
			confirm.add(item.user_id, item.name)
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
		"attack":
			_add_feed("%s maju menyerang %d detik!" % [item.name, item.seconds])
		"ulti_charge":
			_add_feed("%s menyiapkan Semburan Kuah!" % item.name)
		"ulti":
			# Di dekat tembok, supaya nama dan bar troll tidak tertutup.
			_show_banner("Semburan Kuah!", 1010.0)
		"ulti_hit":
			_add_number(item, 56, Color(1.0, 0.65, 0.2))
		"slam_hit":
			_add_number(item, 44, Color(1.0, 0.35, 0.25))
		"slam":
			_slams.append({"pos": item.pos, "age": 0.0})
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
	confirm.clear()


func _show_banner(text: String, y := 584.0) -> void:
	_banner = text
	_banner_y = y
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
		if number.size == font_size and number.age < 0.3 and number.pos.distance_to(at) < (3.0 if sim.soldiers.size() > CROWD else 1.6):
			number.amount += amount
			return
	if _numbers.size() < (12 if sim.soldiers.size() > CROWD else 30):
		_numbers.append({"pos": at, "amount": amount, "size": font_size, "color": color, "age": 0.0, "boss": boss})


## `real_delta` tidak ikut berhenti saat jeda atau dipercepat, karena penonton membaca dalam waktu nyata.
func refresh(tick_alpha: float, delta: float, real_delta: float) -> void:
	confirm.advance(real_delta, func(entries: Array) -> bool:
		return _confirm_rows(entries, {}).size() <= OrderConfirm.MAX_ROWS)
	alpha = tick_alpha
	_banner_age += delta
	for slam in _slams:
		slam.age += delta
	_slams = _slams.filter(func(slam: Dictionary) -> bool: return slam.age < SLAM_TIME)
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
	_draw_retire_boxes()
	_draw_slams()
	_draw_status()
	_draw_feed()
	_draw_confirm()
	if curtain:
		draw_rect(Rect2(0, 0, 1080, 1920), Color(0.1, 0.22, 0.2))
		_text_center("Istirahat sebentar", Vector2(540, 900), 90, Color(1.0, 0.9, 0.35), 18)
		_text_center("Warung buka lagi nanti", Vector2(540, 990), 48, CREAM, 10)
		return
	if _banner_age < 2.6:
		var pop := minf(1.0, _banner_age * 5.0)
		_text_center(_banner, Vector2(540, _banner_y), int(74 * pop) + 1, Color(1.0, 0.9, 0.35), 18)


## Ruang nama dan bar troll dipesan lebih dulu, sebelum label pemain.
func _place_boss_boxes() -> void:
	_boss_boxes.clear()
	for zombie in sim.zombies:
		if not zombie.is_troll or zombie.hp <= 0:
			continue
		var at := _screen(zombie, 6.4)
		var box := Rect2(at.x - 150, maxf(at.y, PANEL_BOTTOM), 300, 64)
		for other in _boss_boxes.values():
			if other.intersects(box):
				box.position.y = other.end.y + 6
		_boss_boxes[zombie.id] = box


func _draw_units() -> void:
	var taken := _taken
	taken.assign(_boss_boxes.values())
	if _banner_age < 2.6:
		taken.append(Rect2(BANNER_BOX.position + Vector2(0, _banner_y - 584.0), BANNER_BOX.size))
	var retiring := sim.soldiers.filter(func(unit: Unit) -> bool: return unit.state == Unit.State.RETIRING)
	if sim.tap_combat:
		retiring = retiring.slice(0, 4)
	for unit: Unit in retiring:
		_draw_retire_tag(unit, taken)
	var crowded := sim.soldiers.size() > CROWD
	var named := _crowd_names() if crowded else {}
	for zombie in sim.zombies:
		if zombie.is_troll:
			continue
		if zombie.hp < zombie.max_hp and zombie.hp > 0:
			var at := _screen(zombie, 2.35)
			_bar(Rect2(at.x - 22, at.y + 14, 44, 6), float(zombie.hp) / zombie.max_hp, Color(0.95, 0.35, 0.3))
	# Yang terdekat ke kamera mendapat nama lebih dulu; nama yang bertumpuk dilewati.
	var people := sim.soldiers + sim.customers + sim.visible_base()
	# Pengirim gift yang sedang bermutasi didahulukan, lalu prajurit yang berperisai.
	people.sort_custom(func(a: Unit, b: Unit) -> bool:
		if (a.gift_timer > 0.0) != (b.gift_timer > 0.0):
			return a.gift_timer > 0.0
		if (sim.shield_ticks_left(a) > 0) != (sim.shield_ticks_left(b) > 0):
			return sim.shield_ticks_left(a) > 0
		if _named_before.has(a.id) != _named_before.has(b.id):
			return _named_before.has(a.id)
		return a.id < b.id if is_equal_approx(a.pos.y, b.pos.y) else a.pos.y > b.pos.y)
	var named_now := {}
	for unit in people:
		if unit.is_soldier() and unit.hp < unit.max_hp and (not crowded or named.has(unit.id)):
			var at := _screen(unit, 2.35)
			var bar := Rect2(at.x - 32, at.y, 64, 9)
			if not _boss_boxes.values().any(func(box: Rect2) -> bool: return box.intersects(bar)):
				_bar(bar, float(unit.hp) / unit.max_hp, Color(0.35, 0.85, 0.4))
	var labels: Array[Dictionary] = []
	var names_bottom := _confirm_box().position.y if confirm.is_showing() else FEED_TOP
	for unit in people:
		if unit.state == Unit.State.RETIRING or (crowded and unit.is_soldier() and not named.has(unit.id)):
			continue
		var lift := sin((1.0 - unit.gift_timer / Config.MUTATE_TIME) * PI) * 2.2 if unit.gift_timer > 0.0 else 0.0
		var at := _screen(unit, 2.35 + lift)
		if at.y > names_bottom:
			continue # tertutup panel bawah
		var width := _text_width(unit.display_name, 30)
		var shielded := sim.shield_ticks_left(unit) > 0
		if shielded:
			# Label pemain berperisai turun ke bawah info troll, bukan disembunyikan.
			for box: Rect2 in _boss_boxes.values():
				if box.intersects(Rect2(at.x - 95, at.y - 72, 190, 72)):
					at.y = box.end.y + 74
		var rect := Rect2(at.x - width / 2 - 5, at.y - 38, width + 10, 36)
		var spaced := rect.grow_individual(8, 2, 8, 2) if crowded else rect
		var free := true
		for other in taken:
			if other.intersects(spaced):
				free = false
				break
		if free:
			taken.append(rect)
			named_now[unit.id] = true
			var color: Color = Color(1.0, 0.87, 0.4) if unit.gift_look else TIER_COLORS[unit.tier - 1]
			_outlined(unit.display_name, Vector2(rect.position.x + 5, at.y - 9), 30, color, 9)
			if shielded:
				_draw_shield_status(unit, Vector2(at.x, rect.position.y), taken)
			elif sim.tap_combat or (unit.state == Unit.State.FIGHTING and not crowded):
				labels.append({"unit": unit, "at": Vector2(at.x, rect.position.y)})
	_named_before = named_now
	# Progres dan jeda setelah semua nama, supaya tidak menghalangi nama orang lain.
	for label in labels:
		if sim.tap_combat:
			_draw_attack_status(label.unit, label.at, taken)
		else:
			_draw_shield_status(label.unit, label.at, taken)


## Sisa jendela serang, atau status di markas. Emas berarti waktunya dari gift.
func _draw_attack_status(unit: Unit, at: Vector2, taken: Array[Rect2]) -> void:
	var left := ceili(unit.attack_ticks() * Config.TICK)
	if unit.state == Unit.State.IN_BASE:
		if left > 0:
			_draw_tag("Tunggu giliran", at, 26, Color(1.0, 0.87, 0.4), taken)
		elif sim.base.size() <= 6:
			_draw_tag("Di markas", at, 26, Color(0.85, 0.95, 1.0), taken)
	elif unit.ulti_timer > 0:
		_draw_tag("KUAH!", at, 34, Color(1.0, 0.65, 0.2), taken)
	elif unit.state in [Unit.State.DEPLOYING, Unit.State.FIGHTING]:
		var gift := unit.gift_left > unit.tap_left
		_draw_tag("%s %d dtk" % ["Gift" if gift else "Serang", left], at, 30, Color(1.0, 0.8, 0.25) if gift else Color(0.6, 1.0, 0.6), taken)


## Nama yang tampil saat ramai: yang bermutasi, naik tingkat, atau berperisai lebih dulu, lalu
## bergiliran setiap beberapa detik supaya setiap penonton sempat melihat namanya.
func _crowd_names() -> Dictionary:
	var result := {}
	var others: Array[Unit] = []
	for unit in sim.soldiers:
		if unit.gift_timer > 0.0 or unit.evolve_timer > 0.0 or sim.shield_ticks_left(unit) > 0:
			if result.size() < 7:
				result[unit.id] = true
		elif unit.state == Unit.State.FIGHTING:
			others.append(unit)
		else:
			result[unit.id] = true # sedang keluar dari warung, tidak berdesakan
	var start := int(sim.time / CROWD_NAME_TIME) * CROWD_NAMES
	for i in mini(CROWD_NAMES, others.size()):
		result[others[(start + i) % others.size()].id] = true
	return result


## Kotak kuning di atas prajurit yang pulang. Digambar lebih dulu dan tidak boleh ditimpa nama lain.
func _draw_retire_tag(unit: Unit, taken: Array[Rect2]) -> void:
	var text := ("%s: tap atau \"serang\"!" if sim.tap_combat else "%s: ketik \"serang\"!") % unit.display_name
	var at := _screen(unit, 2.5)
	var width := _text_width(text, 30) + 28
	var box := Rect2(clampf(at.x - width / 2, 10, 1070 - width), at.y - 46, width, 44)
	if taken.any(func(other: Rect2) -> bool: return other.intersects(box)):
		return
	taken.append(box)
	_retire_boxes.append({"box": box, "text": text})


func _draw_retire_boxes() -> void:
	for item in _retire_boxes:
		draw_style_box(_notice_style, item.box)
		_text_center(item.text, item.box.position + Vector2(item.box.size.x / 2, 33), 30, INK, 0)
	_retire_boxes.clear()


## Mengukur teks cukup mahal, dan kebanyakan teks sama dari frame ke frame.
func _text_width(text: String, font_size: int) -> float:
	var key := "%d|%s" % [font_size, text]
	if not _widths.has(key):
		if _widths.size() > 2000:
			_widths.clear()
		_widths[key] = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return _widths[key]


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
	var width := _text_width(text, font_size)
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
			_bar(Rect2(box.position.x + 6, box.end.y - 20, 288, 16), float(zombie.hp) / zombie.max_hp, Color(0.66, 0.36, 0.86))


## Tulisan besar di titik hantaman, supaya pukulan troll tidak terlewat.
func _draw_slams() -> void:
	for slam in _slams:
		var at := world.camera.unproject_position(Vector3(slam.pos.x, 0.0, slam.pos.y + 1.6))
		var pop := minf(1.0, slam.age * 8.0)
		_text_center("BUUK!", at, int(84 * pop) + 1, Color(1.0, 0.3, 0.2, clampf((SLAM_TIME - slam.age) * 4.0, 0, 1)), 20)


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
	draw_style_box(_panel_style, Rect2(30, y, 1020, 196))
	var title := "Gelombang %d" % sim.wave_number
	if not sim.waves_enabled:
		title = "Uji tampilan"
	else:
		title += " (%s)" % sim.wave_label()
		if sim.difficulty.percent > 100:
			title += " %d%%" % sim.difficulty.percent
	_text(title, Vector2(56, y + 50), 38, INK)
	_text_right(_phase_text(), Vector2(1024, y + 50), 30, Color(0.7, 0.2, 0.12) if sim.phase in [1, 2, 3, 4] else Color(0.12, 0.42, 0.25))
	var ratio := float(sim.wall_hp) / Config.WALL_HP
	var wall_color := Color(0.3, 0.72, 0.38) if ratio > 0.3 else Color(0.88, 0.28, 0.2)
	_bar(Rect2(56, y + 72, 968, 44), ratio, wall_color)
	_text_center("Tembok %d / %d" % [sim.wall_hp, Config.WALL_HP], Vector2(540, y + 106), 32, Color.WHITE, 8)
	var enemies := sim.enemies_left()
	var army := "Prajurit %d" % sim.soldiers.size()
	if sim.tap_combat:
		army = "Maju %d, markas %d" % [sim.soldiers.size(), sim.base.size()]
	_text(army, Vector2(56, y + 164), 34, INK)
	_text_center("Zombie %d" % enemies, Vector2(540, y + 164), 34, INK, 0)
	_text_right("Antre %d" % (sim.pending.size() + sim.customers.size() + (0 if sim.tap_combat else sim.returning.size())), Vector2(1024, y + 164), 34, INK)

	# Tenaga kakek: total like, cadangan damage, dan sisa menuju kredit berikutnya terpisah.
	var engine := sim.like_engine
	var resting := sim.grandpas_resting()
	var hungry := not resting and engine.reserve == 0 and engine.in_flight == 0 \
			and sim.phase in [GameSim.Phase.UNDER_ATTACK, GameSim.Phase.CRITICAL]
	draw_style_box(_panel_style, Rect2(30, y + 208, 1020, 108 if resting or hungry else 62))
	_text("Like %s" % _thousands(engine.accepted_likes), Vector2(56, y + 250), 30, INK)
	_text_center("Cadangan kakek %s" % _thousands(engine.reserve), Vector2(540, y + 250), 30, INK, 0)
	_text_right("Kredit baru %d/%d" % [engine.remainder, Config.LIKES_PER_CREDIT], Vector2(1024, y + 250), 30, INK)
	if resting:
		_text_center("Jatah kakek gelombang ini habis. Like disimpan!", Vector2(540, y + 296), 32, Color(0.7, 0.2, 0.12), 0)
	elif hungry:
		_text_center("Kakek butuh like! 5 like = 1 lemparan", Vector2(540, y + 296), 32, Color(0.7, 0.2, 0.12), 0)
	if show_fps:
		_outlined("%d FPS" % Engine.get_frames_per_second(), Vector2(40, y + 366), 30, Color.WHITE, 8)


func _phase_text() -> String:
	if sim.phase == GameSim.Phase.NORMAL and sim.waves_enabled:
		var wait := sim.wave_wait() - sim.phase_time
		return "Zombie datang %d dtk lagi" % maxi(0, ceili(wait))
	return GameSim.PHASE_NAMES[sim.phase]


## Yang bisa maju lagi, mulai dari yang terbaru.
func _waiting_names() -> Array[String]:
	var names: Array[String] = []
	if sim.tap_combat:
		for unit in sim.base:
			if unit.attack_ticks() == 0:
				names.append(unit.display_name)
	else:
		for entry: Dictionary in sim.resting.values():
			names.append(entry.name)
	names.reverse()
	return names


func _draw_feed() -> void:
	var y := FEED_TOP
	var open := sim.is_village_open()
	var waiting := _waiting_names()
	var resting := open and not waiting.is_empty()
	draw_style_box(_notice_style if resting else _panel_style, Rect2(30, y, 1020, 140))
	if resting:
		# Tetap tampil selama ada yang istirahat, karena kabar biasa cepat tergeser saat ramai.
		_text_center("Punya prajurit? Tap atau \"serang\"  |  Baru? \"bakso\"" if sim.tap_combat
				else "Istirahat? Ketik \"serang\"   |   Baru? Tulis \"bakso\"", Vector2(540, y + 44), 36 if sim.tap_combat else 38, INK, 0)
		var names := waiting.slice(0, 3)
		var more := waiting.size() - names.size()
		_text_center(("Di markas: " if sim.tap_combat else "Istirahat: ") + ", ".join(names) + (" dan %d lainnya" % more if more > 0 else ""),
				Vector2(540, y + 84), 30, Color(0.5, 0.2, 0.08), 0)
	else:
		var hint := "Tulis \"bakso\" untuk ikut, tap layar untuk %s" % ("menyerang" if sim.tap_combat else "bantu kakek")
		if not open:
			hint = "Tulis \"bakso\", pesananmu dilayani saat warung buka"
		_text_center(hint, Vector2(540, y + 44), 34, INK, 0)
	# Kabar terakhir, supaya ucapan gift tidak tertutup status antrean.
	var first := 84 if not resting else 122
	for i in mini(1 if resting else 2, _feed.size()):
		var color := Color(0.62, 0.25, 0.1, clampf(6.0 - _feed[i].age, 0, 1))
		_text_center(_feed[i].text, Vector2(540, y + first + i * 38), 32, color, 0)


## Membagi nama ke baris. Nomor antrean dihitung ulang setiap kali, karena antrean terus maju.
## Tanpa nomor (saat menghitung muat tidaknya) dipakai lebar nomor terpanjang.
func _confirm_rows(entries: Array, numbers: Dictionary) -> Array[String]:
	var rows: Array[String] = []
	var used := 0.0
	for entry: Dictionary in entries:
		var label := "%s #000" % entry.name
		if not numbers.is_empty():
			label = "%s #%d" % [entry.name, numbers[entry.user_id]] if numbers.has(entry.user_id) else str(entry.name)
		var width := _text_width(label, CONFIRM_FONT)
		if rows.is_empty() or used + CONFIRM_GAP + width > 960.0:
			rows.append(label)
			used = width
		else:
			rows[-1] += "   " + label
			used += CONFIRM_GAP + width
	return rows


func _confirm_box() -> Rect2:
	var rows := _confirm_rows(confirm.page, {}).size()
	var height := 60.0 + rows * CONFIRM_ROW
	return Rect2(30, FEED_TOP - height - 10.0, 1020, height)


## Tepat di atas panel kabar, supaya tetap di dalam area aman.
func _draw_confirm() -> void:
	if not confirm.is_showing():
		return
	var box := _confirm_box()
	draw_style_box(_confirm_style, box)
	var title := "Masuk antrean" if sim.is_village_open() else "Pesanan dicatat, dilayani saat warung buka"
	if confirm.skipped > 0:
		title += " (+%d penonton lain)" % confirm.skipped
	_text_center(title, Vector2(540, box.position.y + 40), 30, Color(1.0, 0.9, 0.35), 0)
	var numbers := sim.queue_numbers()
	if numbers.is_empty():
		numbers = {"": 0} # tanpa nomor, bukan lebar perkiraan
	var rows := _confirm_rows(confirm.page, numbers)
	for i in rows.size():
		_text_center(rows[i], Vector2(540, box.position.y + 80 + i * CONFIRM_ROW), CONFIRM_FONT, Color.WHITE, 0)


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


func _rounded(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(18)
	return box


func _bar(rect: Rect2, ratio: float, color: Color) -> void:
	draw_rect(rect.grow(3), Color(0.12, 0.1, 0.1, 0.85))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ratio, 0, 1), rect.size.y)), color)


func _text(text: String, at: Vector2, font_size: int, color: Color) -> void:
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _text_right(text: String, at: Vector2, font_size: int, color: Color, outline := 0) -> void:
	var width := _text_width(text, font_size)
	_outlined(text, at - Vector2(width, 0), font_size, color, outline)


func _text_center(text: String, at: Vector2, font_size: int, color: Color, outline: int) -> void:
	var width := _text_width(text, font_size)
	_outlined(text, at - Vector2(width / 2, 0), font_size, color, outline)


func _outlined(text: String, at: Vector2, font_size: int, color: Color, outline: int) -> void:
	if outline > 0:
		draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, Color(INK, color.a))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
