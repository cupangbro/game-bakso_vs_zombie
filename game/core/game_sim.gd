extends RefCounted
## Otoritas permainan. Tidak bergantung pada tampilan; dijalankan dengan tick tetap.
## Masukan: submit_event(). Keluaran: state yang bisa dibaca dan daftar `fx` untuk tampilan.

const Config := preload("res://core/config.gd")
const Difficulty := preload("res://core/difficulty.gd")
const LikeEngine := preload("res://core/like_engine.gd")
const NameFilter := preload("res://core/name_filter.gd")
const Unit := preload("res://core/unit.gd")

enum Phase { NORMAL, UNDER_ATTACK, CRITICAL, COLLAPSED, HIDEOUT, ALL_CLEAR, REBUILD }

const PHASE_NAMES := {
	Phase.NORMAL: "Warung buka",
	Phase.UNDER_ATTACK: "Zombie menyerang!",
	Phase.CRITICAL: "Tembok kritis!",
	Phase.COLLAPSED: "Kampung runtuh, mengungsi!",
	Phase.HIDEOUT: "Pak Bakso bersembunyi",
	Phase.ALL_CLEAR: "Zombie sudah pergi",
	Phase.REBUILD: "Membangun kembali",
}

var like_engine := LikeEngine.new()
var difficulty := Difficulty.new()
var rng := RandomNumberGenerator.new()
var time := 0.0
var tick_count := 0
var phase := Phase.NORMAL
var phase_time := 0.0
var wave_number := 1
var wave_size := 0
var wave_to_spawn := 0
var trolls_to_spawn := 0
var rebirths := 0
var best_wave := 0
var kills := 0
var wall_hp := Config.WALL_HP
var customers: Array[Unit] = []
var soldiers: Array[Unit] = []
var zombies: Array[Unit] = []
var pending: Array[Dictionary] = []
var fx: Array[Dictionary] = []
## Hanya untuk uji performa: gelombang tidak berjalan.
var waves_enabled := true
## Kontrol host. GIFT_VISUAL_ONLY saat true, GIFT_OFF saat false.
var gift_enabled := true:
	set(value):
		gift_enabled = value
		if not value:
			gift_combat = false
## False saat host menghentikan siaran: event baru ditolak dan tidak dihitung.
var accepting := true
## Profil dasar per ID pemain selama sesi: {name, xp, bowls, waves, seen}. Tidak hilang saat gugur atau runtuh.
var profiles := {}
var blocked_users := {}
## Prajurit yang digantikan: ID pemain -> {name, gift_look}. Mengetik "serang" memajukannya lagi.
var resting := {}
## Sudah mengetik "serang", menunggu tempat di lapangan.
var returning: Array[Dictionary] = []

## Aturan GDD §4A: prajurit hanya maju selama jendela serangnya aktif. False: bertempur sendiri.
var tap_combat := false
## Gift memberi jendela serang dan ulti. Default produksi tetap GIFT_VISUAL_ONLY.
## Mematikannya langsung menghentikan efek yang sudah berjalan, sesuai mode yang dilihat host.
var gift_combat := false:
	set(value):
		if gift_combat and not value:
			_clear_gift_powers()
		gift_combat = value
## Prajurit yang menunggu di markas, dengan HP dan tingkat yang sama.
var base: Array[Unit] = []
## Sumbangan damage per pemain pada gelombang ini: {name, melee, ulti}.
var contribution := {}
## Sisa anggaran semua ulti pada gelombang ini.
var ulti_left := 0

var _ulti_ready_tick := 0
var _next_id := 1
var _spawn_timer := 0.0
var _entry_timer := 0.0
var _throw_tick := 0
var _next_grandpa := 0
var _projectiles: Array[Dictionary] = []
var _wall_quiet := 0.0
var _regen_timer := 0.0
var _seen_events := {}
var _seen_order: Array[String] = []
var _seen_head := 0
var _user_units := {}
var _pending_users := {}
var _cooldowns := {}
## ID pemain -> tick saat perisai boleh diisi lagi. Tetap berjalan setelah avatar gugur.
var _shield_ready := {}
var _wave_fighters := {}
var _resumed := false
var _names := {}
var _served_returning := false
var _wave_time_budget := 0.0
var _wave_started := 0.0
var _wave_wall_loss := 0


func _init(random_seed := 1) -> void:
	rng.seed = random_seed


# --- Masukan ---------------------------------------------------------------

## Event: {id, type: "chat"|"like"|"gift", user_id, name, text, count, gift, combo}
## `gift` adalah nama di Config.GIFT_CATALOG; `combo` sama untuk semua event dalam satu combo.
## Mengembalikan status: accepted, duplicate, invalid, ignored, active, cooldown, full,
## no_soldier ("serang" tanpa prajurit), closed (siaran dihentikan host), blocked (penonton diblokir host).
func submit_event(event: Dictionary) -> String:
	if not accepting:
		return "closed"
	var event_id := str(event.get("id", ""))
	var user_id := str(event.get("user_id", ""))
	var type := str(event.get("type", ""))
	# Like tanpa ID pemain tetap sah untuk Duo Kakek, tetapi tidak mengisi perisai siapa pun.
	if event_id.is_empty() or type not in ["chat", "like", "gift"] or (user_id.is_empty() and type != "like"):
		return "invalid"
	var raw_count: Variant = event.get("count", 1)
	if typeof(raw_count) != TYPE_INT or raw_count <= 0 or raw_count > Config.MAX_COUNT_PER_EVENT:
		return "invalid"
	if _seen_events.has(event_id):
		return "duplicate"
	if blocked_users.has(user_id):
		return "blocked"
	_remember_event(event_id)
	match type:
		"like":
			like_engine.add_likes(raw_count)
			_emit("like", {"count": raw_count})
			_charge_shield(user_id, raw_count)
			if tap_combat:
				_activate(user_id, Config.TAP_TICKS)
			return "accepted"
		"gift":
			return _on_gift(user_id, _safe_name(event, user_id), event) if gift_enabled else "ignored"
	var safe_name := _safe_name(event, user_id)
	var text := str(event.get("text", ""))
	var words := text.strip_edges().to_lower().rstrip("!. ").split(" ", false)
	if not words.is_empty() and words[0] == "serang":
		var status := _on_attack(user_id, safe_name, words.size() == 1)
		if status != "ignored":
			return status
	if not text.strip_edges().to_lower().begins_with("bakso"):
		var safe_text := NameFilter.clean_comment(text)
		if safe_text != "":
			_emit("comment", {"user_id": user_id, "name": safe_name, "text": safe_text})
		return "ignored"
	return _join(user_id, safe_name, false)


## Saringan nama cukup mahal saat 1.000 event per detik, jadi hasilnya diingat per pemain.
func _safe_name(event: Dictionary, user_id: String) -> String:
	var raw := str(event.get("name", ""))
	var known: Array = _names.get(user_id, [])
	if not known.is_empty() and known[0] == raw:
		return known[1]
	if _names.size() >= Config.MAX_CACHED_NAMES:
		_names.clear()
	var safe := NameFilter.clean(raw, user_id)
	_names[user_id] = [raw, safe]
	return safe


func _remember_event(event_id: String) -> void:
	_seen_events[event_id] = true
	if _seen_order.size() < Config.MAX_REMEMBERED_EVENTS:
		_seen_order.append(event_id)
		return
	_seen_events.erase(_seen_order[_seen_head])
	_seen_order[_seen_head] = event_id
	_seen_head = (_seen_head + 1) % Config.MAX_REMEMBERED_EVENTS


## "serang" memajukan lagi prajurit yang sedang istirahat, tanpa antre dan makan dari awal.
func _on_attack(user_id: String, safe_name: String, only_command: bool) -> String:
	var unit := _user_units.get(user_id) as Unit
	if tap_combat and _activate(user_id, Config.TAP_TICKS):
		return "accepted"
	if unit != null and unit.state == Unit.State.RETIRING and not unit.wants_back:
		unit.wants_back = true
		_emit("notice", {"text": "%s siap maju lagi!" % safe_name})
		return "accepted"
	if unit != null or _pending_users.has(user_id) or _is_returning(user_id):
		return "active"
	if resting.has(user_id):
		return _return_to_fight(user_id, false)
	if only_command:
		_emit("notice", {"text": "%s, tulis \"bakso\" dulu untuk ikut" % safe_name})
		return "no_soldier"
	return "ignored" # kalimat seperti "serang trollnya!" dari yang belum ikut adalah komentar


## Memulai atau menyegarkan jendela serang. False bila pemain belum punya prajurit.
func _activate(user_id: String, ticks: int, from_gift := false) -> bool:
	var unit := _user_units.get(user_id) as Unit
	if unit == null or not unit.is_soldier():
		return false
	var idle := unit.attack_ticks() == 0
	if from_gift:
		unit.gift_left = maxi(unit.gift_left, ticks)
	else:
		unit.tap_left = ticks
	if unit.state == Unit.State.IN_BASE and not _is_returning(user_id):
		returning.append({"user_id": user_id, "name": unit.display_name, "gift_look": unit.gift_look, "unit": unit})
	elif unit.state == Unit.State.RETIRING and not unit.rotated and (not unit.past_gate or _field_room() > 0):
		# Berbalik di tempat. Kalau lapangan penuh, ia sampai di markas dulu lalu ikut giliran.
		unit.state = Unit.State.DEPLOYING if unit.past_gate else Unit.State.FIGHTING
		unit.past_gate = false
		unit.base_slot = -1
	if idle:
		_emit("attack", {"unit": unit, "name": unit.display_name, "seconds": roundi(ticks * Config.TICK), "gift": from_gift})
	return true


## Waktu dan ulti dari gift hilang, termasuk yang sedang diisi. Waktu dari tap tetap.
func _clear_gift_powers() -> void:
	for unit in soldiers + base:
		unit.gift_left = 0
		unit.ulti_pending = 0
		unit.ulti_timer = 0
	returning = returning.filter(func(entry: Dictionary) -> bool:
		return not entry.has("unit") or (entry.unit as Unit).attack_ticks() > 0)


## Prajurit dan zombie saling merujuk sebagai sasaran; dilepas supaya memorinya bebas.
func dispose() -> void:
	for unit in soldiers + zombies + base + customers:
		unit.target = null


func _is_returning(user_id: String) -> bool:
	return returning.any(func(entry: Dictionary) -> bool: return entry.user_id == user_id)


func _return_to_fight(user_id: String, gift_look: bool) -> String:
	var entry: Dictionary = resting[user_id]
	resting.erase(user_id)
	returning.append({"user_id": user_id, "name": entry.name, "gift_look": entry.gift_look or gift_look})
	_emit("notice", {"text": "%s siap maju lagi!" % entry.name})
	return "accepted"


func _join(user_id: String, safe_name: String, gift_look: bool) -> String:
	if resting.has(user_id):
		return _return_to_fight(user_id, gift_look)
	if _user_units.has(user_id) or _pending_users.has(user_id) or _is_returning(user_id):
		if tap_combat and _user_units.has(user_id) and (_user_units[user_id] as Unit).state == Unit.State.IN_BASE:
			_emit("notice", {"text": "%s, tap atau ketik \"serang\" untuk maju" % safe_name})
		return "active"
	if _cooldowns.get(user_id, 0.0) > time:
		_emit("notice", {"text": "%s bisa pesan lagi dalam %d dtk" % [safe_name, ceili(_cooldowns[user_id] - time)]})
		return "cooldown"
	if pending.size() >= Config.MAX_PENDING:
		_emit("notice", {"text": "Antrean penuh. Coba pesan lagi sebentar lagi."})
		return "full"
	_cooldowns.erase(user_id)
	_pending_users[user_id] = true
	pending.append({"user_id": user_id, "name": safe_name, "gift_look": gift_look})
	_emit("joined", {"user_id": user_id, "name": safe_name})
	return "accepted"


## GIFT_VISUAL_ONLY: mutasi kosmetik dan ucapan, tanpa perubahan statistik. Hanya `gift_combat`
## di simulator yang menambah jendela serang dan ulti; pengirim tanpa prajurit tetap visual saja.
## Ucapan terima kasih selalu tampil. Nilai kembali adalah status masuk antrean, jadi
## pengirim baru bisa mendapat "full" atau "cooldown".
func _on_gift(user_id: String, safe_name: String, event: Dictionary) -> String:
	var combo := str(event.get("combo", ""))
	if combo != "":
		var key := "combo:%s:%s" % [user_id, combo]
		if _seen_events.has(key):
			return "duplicate"
		_remember_event(key)
	var category: int = Config.GIFT_CATALOG.get(str(event.get("gift", "")), -1)
	if tap_combat and gift_combat and category >= 0 and _activate(user_id, Config.GIFT_TICKS[category], true):
		if category >= Config.Gift.DONUT:
			var sender := _user_units[user_id] as Unit
			sender.ulti_pending = mini(sender.ulti_pending + 1, Config.ULTI_MAX_PENDING)
	_emit("gift", {"name": safe_name, "user_id": user_id})
	if _user_units.has(user_id):
		var unit := _user_units[user_id] as Unit
		if unit.gift_timer <= 0.0:
			unit.gift_timer = Config.MUTATE_TIME
			_emit("gift_mutate", {"unit": unit, "pos": unit.pos})
		return "accepted"
	for entry in pending + returning:
		if entry.user_id == user_id:
			entry.gift_look = true
			return "accepted"
	return _join(user_id, safe_name, true)


## Dipanggil setelah deduplikasi. Hanya prajurit yang sudah bertempur yang mengisi perisai,
## supaya perisai tidak habis sebelum sampai di medan. Kelebihan like dalam satu kiriman
## tidak disimpan untuk perisai berikutnya, tetapi sudah masuk cadangan kakek.
func _charge_shield(user_id: String, count: int) -> void:
	var unit := _user_units.get(user_id) as Unit
	if unit == null or unit.state != Unit.State.FIGHTING or shield_cooldown_ticks(user_id) > 0:
		return
	unit.shield_likes += count
	if unit.shield_likes < Config.SHIELD_LIKES:
		return
	unit.shield_likes = 0
	unit.shield_until = tick_count + Config.SHIELD_TICKS
	_shield_ready[user_id] = tick_count + Config.SHIELD_COOLDOWN_TICKS
	_emit("shield", {"unit": unit, "pos": unit.pos, "name": unit.display_name})


func shield_ticks_left(unit: Unit) -> int:
	return maxi(0, unit.shield_until - tick_count)


func shield_cooldown_ticks(user_id: String) -> int:
	return maxi(0, _shield_ready.get(user_id, 0) - tick_count)


# --- Tingkat mutasi dan XP gratis (GDD §5) ----------------------------------

func tier_of(user_id: String) -> int:
	var xp: int = profiles[user_id].xp if profiles.has(user_id) else 0
	var tier := 1
	for i in Config.TIERS.size():
		if xp >= Config.TIERS[i].xp:
			tier = i + 1
	return tier


func _profile(user_id: String, safe_name: String) -> Dictionary:
	if not profiles.has(user_id):
		profiles[user_id] = {"name": safe_name, "xp": 0, "bowls": 0, "waves": 0, "seen": 0}
	profiles[user_id].seen = int(Time.get_unix_time_from_system())
	return profiles[user_id]


func _award(user_id: String, xp: int) -> void:
	if not profiles.has(user_id):
		return
	profiles[user_id].xp += xp
	var unit := _user_units.get(user_id) as Unit
	if unit != null and unit.is_soldier() and unit.hp > 0 and tier_of(user_id) > unit.tier:
		_set_tier(unit, tier_of(user_id))
		unit.evolve_timer = Config.EVOLVE_TIME
		_emit("evolve", {"unit": unit, "pos": unit.pos, "name": unit.display_name, "user_id": user_id, "tier": unit.tier})


## HP yang sudah hilang tetap hilang, supaya naik tingkat bukan penyembuhan penuh.
func _set_tier(unit: Unit, tier: int) -> void:
	var lost := unit.max_hp - unit.hp
	unit.tier = tier
	unit.max_hp = Config.TIERS[tier - 1].hp
	unit.hp = unit.max_hp - lost


# --- Simpan dan pulihkan (GDD §19) -------------------------------------------

## Yang disimpan: progres gratis, keadaan kampung, dan daftar blokir. Tampilan gift, prajurit, dan
## antrean tidak ikut, jadi penonton memesan lagi setelah permainan dibuka.
func snapshot() -> Dictionary:
	var fallen := not is_village_open()
	return {
		"profiles": profiles.duplicate(true),
		"blocked": blocked_users.duplicate(),
		"village": {
			"wave_number": 1 if fallen else wave_number,
			"difficulty": difficulty.percent,
			"wall_hp": Config.WALL_HP if fallen else wall_hp,
			"rebirths": rebirths + (1 if fallen else 0),
			"best_wave": best_wave, "kills": kills,
			"accepted_likes": like_engine.accepted_likes, "remainder": like_engine.remainder,
			# Lemparan yang masih melayang dihitung sebagai cadangan supaya neraca tetap cocok.
			"reserve": like_engine.reserve + like_engine.in_flight, "applied_total": like_engine.applied_total,
		},
	}


## Dipanggil pada sesi kosong. Gelombang yang terputus dimulai lagi dari awal.
func restore(data: Dictionary) -> void:
	profiles = data.profiles.duplicate(true)
	blocked_users = data.blocked.duplicate()
	var village: Dictionary = data.village
	wave_number = maxi(1, village.wave_number)
	difficulty.percent = clampi(village.difficulty, 100, Config.DIFFICULTY_MAX_PERCENT)
	wall_hp = clampi(village.wall_hp, 1, Config.WALL_HP)
	rebirths = village.rebirths
	best_wave = village.best_wave
	kills = village.kills
	like_engine.restore(village)
	_resumed = wave_number > 1


# --- Kontrol host ----------------------------------------------------------

## Penonton yang diblokir tidak bisa ikut lagi dan namanya hilang dari layar. Prajuritnya tetap
## bertempur tanpa nama asli supaya hasil gelombang tidak berubah.
func block_user(user_id: String) -> void:
	blocked_users[user_id] = true
	var safe_name := NameFilter.neutral(user_id)
	if _user_units.has(user_id):
		(_user_units[user_id] as Unit).display_name = safe_name
	if profiles.has(user_id):
		profiles[user_id].name = safe_name
	pending = pending.filter(func(entry: Dictionary) -> bool: return entry.user_id != user_id)
	_pending_users.erase(user_id)
	resting.erase(user_id)
	returning = returning.filter(func(entry: Dictionary) -> bool: return entry.user_id != user_id)
	for unit in base:
		if unit.user_id == user_id:
			_leave_base(unit)
			_user_units.erase(user_id)
			break


func unblock_user(user_id: String) -> void:
	blocked_users.erase(user_id)


# --- Kontrol operator ------------------------------------------------------

func start_wave_now() -> void:
	if phase == Phase.NORMAL:
		_start_wave()


func skip_to_heavy_wave() -> void:
	if phase == Phase.NORMAL:
		wave_number = maxi(wave_number, Config.WAVES.size())
		_start_wave()


func summon_troll() -> void:
	if is_village_open() and zombies.size() < Config.MAX_ZOMBIES:
		add_troll()


func break_wall() -> void:
	if is_village_open():
		_hit_wall(wall_hp)


# --- Simulasi --------------------------------------------------------------

func tick() -> void:
	var dt := Config.TICK
	time += dt
	tick_count += 1
	phase_time += dt
	for unit in customers + soldiers + zombies + base:
		unit.prev_pos = unit.pos
		unit.evolve_timer = maxf(0.0, unit.evolve_timer - dt)
		if unit.gift_timer > 0.0:
			unit.gift_timer = maxf(0.0, unit.gift_timer - dt)
			# Tampilan baru muncul di puncak animasi.
			if unit.gift_timer <= Config.MUTATE_TIME / 2.0:
				unit.gift_look = true
	match phase:
		Phase.NORMAL:
			if waves_enabled and phase_time >= wave_wait():
				_start_wave()
		Phase.UNDER_ATTACK, Phase.CRITICAL:
			_spawn_zombies(dt)
		Phase.COLLAPSED:
			if phase_time >= Config.EVACUATE_TIME:
				_set_phase(Phase.HIDEOUT)
		Phase.HIDEOUT:
			_update_hideout()
		Phase.ALL_CLEAR:
			if phase_time >= Config.ALL_CLEAR_TIME:
				_set_phase(Phase.REBUILD)
		Phase.REBUILD:
			if phase_time >= Config.REBUILD_TIME:
				_finish_rebuild()
	if is_village_open():
		_admit_customers(dt)
		_rotate_soldiers()
		_update_customers(dt)
		_update_soldiers(dt)
	_update_zombies(dt)
	_update_projectiles()
	if is_village_open():
		_update_throws()
		_remove_dead()
		_update_wall(dt)
		_check_wave_end()


## Jeda sebelum gelombang berikutnya.
func wave_wait() -> float:
	if _resumed:
		return Config.RESUME_DELAY
	return Config.FIRST_WAVE_DELAY if wave_number == 1 else Config.WAVE_REST


func is_village_open() -> bool:
	return phase <= Phase.CRITICAL


func heavy_wave() -> bool:
	return wave_number >= Config.WAVES.size()


## Jatah damage gelombang ini habis. Like baru tetap dihitung dan masuk cadangan.
func grandpas_resting() -> bool:
	return phase in [Phase.UNDER_ATTACK, Phase.CRITICAL] and like_engine.wave_budget == 0 \
			and like_engine.in_flight == 0


func _set_phase(next: Phase) -> void:
	phase = next
	phase_time = 0.0
	_emit("phase", {"phase": next})


func _start_wave() -> void:
	_resumed = false
	wave_size = Config.WAVES[mini(wave_number, Config.WAVES.size()) - 1]
	wave_size += maxi(0, wave_number - Config.WAVES.size()) * Config.HEAVY_WAVE_GROWTH
	@warning_ignore("integer_division")
	wave_size = wave_size * difficulty.percent / 100
	wave_to_spawn = wave_size
	trolls_to_spawn = Config.TROLLS[mini(wave_number, Config.TROLLS.size()) - 1]
	trolls_to_spawn += maxi(0, wave_number - Config.TROLLS.size())
	@warning_ignore("integer_division")
	trolls_to_spawn = trolls_to_spawn * difficulty.percent / 100
	_spawn_timer = 0.0
	var total_hp := wave_size * Config.ZOMBIE_HP + trolls_to_spawn * Config.TROLL_HP
	like_engine.start_wave(total_hp)
	_wave_fighters.clear()
	contribution.clear()
	@warning_ignore("integer_division")
	ulti_left = total_hp * Config.ULTI_WAVE_PERCENT / 100
	_wave_wall_loss = 0
	_wave_time_budget = Difficulty.time_budget(wave_size, _spawn_interval(), total_hp)
	_wave_started = time
	_set_phase(Phase.UNDER_ATTACK)


func _spawn_interval() -> float:
	# Musuh juga datang lebih rapat; tanpa ini pasukan besar tidak pernah merasakan kenaikannya.
	return (Config.SPAWN_INTERVAL_HEAVY if heavy_wave() else Config.SPAWN_INTERVAL_NORMAL) * 100.0 / difficulty.percent


func enemies_left() -> int:
	return zombies.size() + wave_to_spawn + trolls_to_spawn


func wave_label() -> String:
	return Config.WAVE_LABELS[mini(wave_number, Config.WAVE_LABELS.size()) - 1]


func _spawn_zombies(dt: float) -> void:
	if zombies.size() >= Config.MAX_ZOMBIES:
		return
	# Troll datang setelah separuh gelombang keluar, satu per satu.
	if trolls_to_spawn > 0 and wave_to_spawn * 2 <= wave_size and not _troll_at_gate():
		trolls_to_spawn -= 1
		add_troll()
		return
	if wave_to_spawn == 0:
		return
	_spawn_timer -= dt
	if _spawn_timer > 0.0:
		return
	_spawn_timer += _spawn_interval()
	wave_to_spawn -= 1
	add_zombie(Vector2(rng.randf_range(-Config.ARENA_HALF_WIDTH, Config.ARENA_HALF_WIDTH), Config.SPAWN_Y))


func add_zombie(at: Vector2) -> Unit:
	var zombie := _new_unit(at, Config.ZOMBIE_HP)
	zombie.is_zombie = true
	zombie.state = Unit.State.ZOMBIE_ADVANCING
	zombies.append(zombie)
	return zombie


func add_troll() -> Unit:
	var troll := _new_unit(Vector2(rng.randf_range(-2.5, 2.5), Config.SPAWN_Y), Config.TROLL_HP)
	troll.is_zombie = true
	troll.is_troll = true
	troll.radius = Config.TROLL_RADIUS
	troll.state = Unit.State.ZOMBIE_ADVANCING
	zombies.append(troll)
	_emit("troll", {"unit": troll})
	return troll


func _troll_at_gate() -> bool:
	for zombie in zombies:
		if zombie.is_troll and zombie.pos.y < Config.SPAWN_Y + 4.0:
			return true
	return false


## Untuk uji performa dan tampilan saja.
func add_test_soldier(user_id: String, display_name: String, at: Vector2, tier := 1) -> Unit:
	var soldier := _new_unit(at, Config.SOLDIER_HP)
	soldier.user_id = user_id
	soldier.display_name = display_name
	soldier.state = Unit.State.FIGHTING
	soldier.fighting_since = time
	_profile(user_id, display_name).xp = Config.TIERS[tier - 1].xp
	_set_tier(soldier, tier)
	_user_units[user_id] = soldier
	soldiers.append(soldier)
	return soldier


func _new_unit(at: Vector2, hp: int) -> Unit:
	var unit := Unit.new()
	unit.id = _next_id
	_next_id += 1
	unit.pos = at
	unit.prev_pos = at
	unit.hp = hp
	unit.max_hp = hp
	return unit


func _admit_customers(dt: float) -> void:
	_entry_timer -= dt
	if pending.is_empty() or _entry_timer > 0.0 or customers.size() >= Config.MAX_VISIBLE_CUSTOMERS:
		return
	_entry_timer = 1.0 / Config.MAX_ENTRIES_PER_SECOND
	var entry: Dictionary = pending.pop_front()
	_pending_users.erase(entry.user_id)
	var unit := _new_unit(Vector2(rng.randf_range(-1.0, 1.0), Config.ENTRANCE_Y), Config.SOLDIER_HP)
	unit.user_id = entry.user_id
	unit.display_name = entry.name
	unit.gift_look = entry.gift_look
	unit.state = Unit.State.WALKING_IN
	_user_units[unit.user_id] = unit
	customers.append(unit)


## Nomor antrean per penonton, mulai dari 1. Kosong saat prajurit yang kembali ikut mengantre,
## karena kedua jalur bergantian dan urutannya tidak bisa dipastikan.
func queue_numbers() -> Dictionary:
	var result := {}
	if not returning.is_empty() and not tap_combat:
		return result
	for unit in customers:
		if unit.slot < 0 and unit.state in [Unit.State.WALKING_IN, Unit.State.QUEUED]:
			result[unit.user_id] = result.size() + 1
	for entry in pending:
		result[entry.user_id] = result.size() + 1
	return result


func queue_position(index: int) -> Vector2:
	# Antrean berkelok, 6 orang per baris, dari gerobak ke pintu masuk.
	@warning_ignore("integer_division")
	var row := index / 6
	var column := index % 6
	if row % 2 == 1:
		column = 5 - column
	return Vector2(-3.4 + column * 1.36, Config.CART.y + 3.0 + row * 1.15)


func table_position(slot: int) -> Vector2:
	return Vector2(-3.4 + slot * 1.7, Config.CART.y + 1.5)


## Saat lapangan penuh dan ada yang menunggu, prajurit yang paling lama bertempur pulang dulu.
func _rotate_soldiers() -> void:
	if tap_combat:
		_rotate_tappers()
		return
	var waiting := returning.size()
	var eating := 0
	for unit in customers:
		if unit.slot >= 0:
			eating += 1
		else:
			waiting += 1
	var room := Config.MAX_SOLDIERS - soldiers.size() - eating
	# Yang kembali dan yang baru masuk bergiliran, supaya pelanggan baru tidak tersisih.
	var newcomer_ready := eating < Config.SERVING_SLOTS and customers.any(
			func(unit: Unit) -> bool: return unit.slot < 0 and unit.state == Unit.State.QUEUED)
	if room > 0 and not returning.is_empty() and not (_served_returning and newcomer_ready):
		_served_returning = true
		_deploy_returning(returning.pop_front())
		return
	if room > 0 or waiting == 0:
		return
	var retiring := 0
	var oldest: Unit = null
	for unit in soldiers:
		if unit.state == Unit.State.RETIRING:
			retiring += 1
		elif unit.state == Unit.State.FIGHTING and unit.gift_timer <= 0.0 and unit.evolve_timer <= 0.0 \
				and shield_ticks_left(unit) == 0 and time - unit.fighting_since >= Config.MIN_DUTY_TIME \
				and (oldest == null or unit.fighting_since < oldest.fighting_since):
			oldest = unit
	if oldest == null or retiring >= mini(waiting, Config.MAX_RETIRING):
		return
	_release_target(oldest)
	oldest.state = Unit.State.RETIRING
	oldest.shield_likes = 0
	_emit("retire", {"unit": oldest, "user_id": oldest.user_id, "name": oldest.display_name})


## Orang yang sedang bermutasi atau sudah masuk gerbang tidak memakai tempat di lapangan.
func _field_room() -> int:
	var room := Config.MAX_SOLDIERS
	for unit in soldiers:
		if unit.state != Unit.State.MUTATING and not (unit.state == Unit.State.RETIRING and unit.past_gate):
			room -= 1
	return room


## Pada aturan tap, yang bergiliran hanya prajurit; pelanggan makan lalu menunggu di markas.
func _rotate_tappers() -> void:
	if returning.is_empty():
		return
	if _field_room() > 0:
		var unit: Unit = returning.pop_front().unit
		if unit.base_slot < 0:
			unit.pos = _gate(unit) + Vector2(0.0, 1.0)
			unit.prev_pos = unit.pos
		_leave_base(unit)
		unit.state = Unit.State.DEPLOYING
		soldiers.append(unit)
		return
	var retiring := 0
	var oldest: Unit = null
	for unit in soldiers:
		if unit.rotated:
			retiring += 1
		elif unit.state == Unit.State.FIGHTING and unit.gift_timer <= 0.0 and unit.evolve_timer <= 0.0 \
				and unit.ulti_timer == 0 and shield_ticks_left(unit) == 0 \
				and time - unit.fighting_since >= Config.MIN_DUTY_TIME \
				and (oldest == null or unit.fighting_since < oldest.fighting_since):
			oldest = unit
	if oldest == null or retiring >= mini(returning.size(), Config.MAX_RETIRING):
		return
	# Sisa waktu gift tidak hangus; ia ikut giliran lagi setelah sampai di markas.
	oldest.tap_left = 0
	oldest.rotated = true
	_send_home(oldest)
	_emit("retire", {"unit": oldest, "user_id": oldest.user_id, "name": oldest.display_name})


func _send_home(unit: Unit) -> void:
	_release_target(unit)
	unit.past_gate = unit.pos.y > Config.GATE.y - 0.8
	unit.state = Unit.State.RETIRING
	unit.shield_likes = 0
	unit.base_slot = _free_base_slot()


func _free_base_slot() -> int:
	var used := {}
	for unit in base + soldiers:
		used[unit.base_slot] = true
	for slot in Config.MAX_BASE_VISIBLE:
		if not used.has(slot):
			return slot
	return -1


## Jalur lewat gerbang dan samping gerobak berbeda per prajurit, supaya rombongan tidak menumpuk.
func _gate(unit: Unit) -> Vector2:
	if not tap_combat:
		return Config.GATE + Vector2(0.0, -0.8)
	return Config.GATE + Vector2((unit.id % 7 - 3) * 0.6, -0.8)


func _march_speed(unit: Unit) -> float:
	return Config.RETIRE_SPEED * (0.8 + (unit.id * 7 % 10) * 0.04)


## Satu baris di balik tembok, di kiri dan kanan supaya jalan ke gerbang tetap terbuka.
func base_position(slot: int) -> Vector2:
	var side := -1.0 if slot % 2 == 0 else 1.0
	@warning_ignore("integer_division")
	var column := slot / 2
	return Vector2(side * (1.9 + column * 0.95), 1.2)


func visible_base() -> Array[Unit]:
	return base.filter(func(unit: Unit) -> bool: return unit.base_slot >= 0)


func _enter_base(unit: Unit) -> void:
	soldiers.erase(unit)
	if blocked_users.has(unit.user_id):
		_user_units.erase(unit.user_id)
		return
	unit.state = Unit.State.IN_BASE
	unit.past_gate = false
	unit.rotated = false
	unit.fighting_since = 0.0
	base.append(unit)
	if unit.attack_ticks() > 0:
		returning.append({"user_id": unit.user_id, "name": unit.display_name, "gift_look": unit.gift_look, "unit": unit})
	if base.size() > Config.MAX_BASE:
		# Yang paling lama diam memberi tempat; penontonnya bisa memesan lagi.
		for idle in base:
			if idle.attack_ticks() == 0:
				_leave_base(idle)
				_user_units.erase(idle.user_id)
				break


func _leave_base(unit: Unit) -> void:
	base.erase(unit)
	unit.base_slot = -1


## Jendela serang hanya berkurang saat di lapangan, jadi waktu menunggu giliran tidak hangus.
func _update_window(unit: Unit) -> void:
	if unit.state != Unit.State.DEPLOYING and unit.state != Unit.State.FIGHTING:
		return
	unit.tap_left = maxi(0, unit.tap_left - 1)
	unit.gift_left = maxi(0, unit.gift_left - 1)
	if unit.attack_ticks() == 0 and unit.ulti_timer == 0:
		_send_home(unit)
		_emit("retreat", {"unit": unit, "name": unit.display_name})


func _deploy_returning(entry: Dictionary) -> void:
	var side := 1.0 if _next_id % 2 == 0 else -1.0
	var unit := _new_unit(Vector2(Config.HOME.x * side, Config.HOME.y), Config.SOLDIER_HP)
	unit.user_id = entry.user_id
	unit.display_name = entry.name
	unit.gift_look = entry.gift_look
	unit.state = Unit.State.DEPLOYING
	_set_tier(unit, tier_of(unit.user_id))
	_user_units[unit.user_id] = unit
	soldiers.append(unit)
	_emit("returned", {"name": unit.display_name})


## Titik di samping gerobak, supaya tidak berjalan menembusnya.
func _cart_detour(unit: Unit) -> Vector2:
	var side := 2.6 if not tap_combat else 2.3 + (unit.id % 4) * 0.4
	return Vector2(-side if unit.pos.x < 0.0 else side, Config.CART.y - 1.6)


func _walk_home(unit: Unit, dt: float) -> bool:
	if not unit.past_gate:
		unit.past_gate = _move(unit, _gate(unit), _march_speed(unit) if tap_combat else Config.RETIRE_SPEED, dt)
		return false
	if tap_combat:
		var via := _cart_detour(unit)
		if unit.pos.y > via.y + 0.1:
			_move(unit, via, _march_speed(unit), dt)
			return false
		if unit.base_slot >= 0:
			return _move(unit, base_position(unit.base_slot), _march_speed(unit), dt)
		return true # tidak kebagian tempat berdiri: hilang di balik gerbang
	var side := 1.0 if unit.id % 2 == 0 else -1.0
	return _move(unit, Vector2(Config.HOME.x * side, Config.HOME.y), Config.RETIRE_SPEED, dt)


func _finish_retiring(unit: Unit) -> void:
	if tap_combat:
		_enter_base(unit)
		return
	soldiers.erase(unit)
	_user_units.erase(unit.user_id)
	if blocked_users.has(unit.user_id):
		return
	resting[unit.user_id] = {"name": unit.display_name, "gift_look": unit.gift_look or unit.gift_timer > 0.0}
	if unit.wants_back:
		_return_to_fight(unit.user_id, false)


func _update_customers(dt: float) -> void:
	var used := {}
	for unit in customers:
		if unit.slot >= 0:
			used[unit.slot] = true
	# Prajurit yang sedang makan dihitung supaya batas 100 tidak terlampaui.
	var room := Config.SERVING_SLOTS if tap_combat else Config.MAX_SOLDIERS - soldiers.size() - used.size()
	var queue_index := 0
	var finished: Array[Unit] = []
	for unit in customers:
		if unit.slot < 0:
			if room > 0 and used.size() < Config.SERVING_SLOTS and unit.state == Unit.State.QUEUED:
				for slot in Config.SERVING_SLOTS:
					if not used.has(slot):
						unit.slot = slot
						break
				used[unit.slot] = true
				_served_returning = false
				room -= 1
				unit.state = Unit.State.ORDERING
				unit.timer = Config.ORDER_TIME
			else:
				if _move(unit, queue_position(queue_index), Config.CUSTOMER_SPEED, dt):
					unit.state = Unit.State.QUEUED
				queue_index += 1
				continue
		var seated := _move(unit, table_position(unit.slot), Config.CUSTOMER_SPEED, dt)
		if unit.state == Unit.State.EATING and not seated:
			continue
		unit.timer -= dt
		if unit.timer > 0.0:
			continue
		if unit.state == Unit.State.ORDERING:
			unit.state = Unit.State.EATING
			unit.timer = Config.EAT_TIME
		else:
			finished.append(unit)
	for unit in finished:
		customers.erase(unit)
		unit.slot = -1
		unit.state = Unit.State.MUTATING
		unit.timer = Config.MUTATE_TIME
		soldiers.append(unit)
		_profile(unit.user_id, unit.display_name).bowls += 1
		_set_tier(unit, tier_of(unit.user_id))
		_emit("mutate", {"unit": unit, "pos": unit.pos, "name": unit.display_name, "user_id": unit.user_id, "tier": unit.tier})


func _update_soldiers(dt: float) -> void:
	var home: Array[Unit] = []
	for unit in soldiers:
		if tap_combat:
			_update_window(unit)
		match unit.state:
			Unit.State.MUTATING:
				unit.timer -= dt
				if unit.timer <= 0.0:
					if tap_combat and (unit.attack_ticks() == 0 or _field_room() <= 0):
						_send_home(unit)
					else:
						unit.state = Unit.State.DEPLOYING
			Unit.State.DEPLOYING:
				# Lewat samping gerobak, lalu keluar melalui gerbang.
				var via := _cart_detour(unit)
				var speed := _march_speed(unit) if tap_combat else Config.SOLDIER_SPEED
				var goal := via if unit.pos.y > via.y + 0.1 else _gate(unit)
				if _move(unit, goal, speed, dt) and goal != via:
					unit.state = Unit.State.FIGHTING
					# Berbalik saat pulang tidak mengulang hitungan lama bertempur.
					if not tap_combat or unit.fighting_since == 0.0:
						unit.fighting_since = time
			Unit.State.FIGHTING:
				if not _update_ulti(unit):
					_fight(unit, dt)
			Unit.State.RETIRING:
				if _walk_home(unit, dt):
					home.append(unit)
	for unit in home:
		_finish_retiring(unit)
	_separate(soldiers, dt)
	_separate(zombies, dt)
	# Barisan tidak pernah melewati batas kejar, supaya tidak hilang di balik panel atas.
	for unit in soldiers:
		if unit.state == Unit.State.FIGHTING:
			unit.pos.y = maxf(unit.pos.y, Config.CHASE_LIMIT_Y)


## Mendorong unit yang terlalu rapat supaya karakter dan namanya tetap terbaca.
func _separate(units: Array[Unit], dt: float) -> void:
	var pushes := {}
	for i in units.size():
		var a := units[i]
		if a.state != Unit.State.FIGHTING and a.state != Unit.State.ZOMBIE_ADVANCING:
			continue
		for j in range(i + 1, units.size()):
			var b := units[j]
			if b.state != a.state:
				continue
			var gap := a.pos - b.pos
			var distance := gap.length()
			var space := Config.PERSONAL_SPACE + a.radius + b.radius
			if distance >= space - Config.PUSH_SLACK:
				continue
			if distance < 0.01:
				gap = Vector2(1.0, 0.0)
				distance = 1.0
			var push := gap / distance * (space - distance) * dt * 1.5
			# Troll tidak terdorong oleh zombie kecil.
			if not a.is_troll or b.is_troll:
				pushes[a] = pushes.get(a, Vector2.ZERO) + push
			if not b.is_troll or a.is_troll:
				pushes[b] = pushes.get(b, Vector2.ZERO) - push
	# Dijumlahkan dulu lalu dibatasi; dorongan dari dua sisi saling meniadakan.
	for unit in units:
		if unit.state != Unit.State.FIGHTING and unit.state != Unit.State.ZOMBIE_ADVANCING:
			continue
		var wanted: Vector2 = (pushes.get(unit, Vector2.ZERO) as Vector2).limit_length(Config.MAX_PUSH)
		unit.push = unit.push.lerp(wanted, 0.3)
		if unit.push.length() > 0.01:
			unit.pos = _in_field(unit.pos + unit.push)


func _in_field(at: Vector2) -> Vector2:
	return Vector2(clampf(at.x, -Config.ARENA_HALF_WIDTH, Config.ARENA_HALF_WIDTH), minf(at.y, Config.WALL_Y - 0.8))


func _fight(unit: Unit, dt: float) -> void:
	unit.attack_timer = maxf(0.0, unit.attack_timer - dt)
	var target := unit.target as Unit
	if target == null or target.hp <= 0 or (tick_count + unit.id) % 5 == 0:
		if target != null:
			target.attackers -= 1
		target = _pick_target(unit)
		unit.target = target
		if target != null:
			target.attackers += 1
	if target == null:
		unit.engaged = false
		@warning_ignore("integer_division")
		var row := (unit.id / 8) % 4
		_move(unit, Vector2(-4.2 + (unit.id % 8) * 1.2, Config.GUARD_Y - row * 1.0), Config.SOLDIER_SPEED, dt)
		return
	var reach := Config.MELEE_RANGE + target.radius + (Config.HOLD_RANGE if unit.engaged else 0.0)
	unit.engaged = unit.pos.distance_to(target.pos) <= reach
	if not unit.engaged:
		# Sebar posisi di sekitar sasaran agar nama tidak menumpuk.
		var angle := float(unit.id % 7) / 7.0 * PI
		_move(unit, target.pos + Vector2(cos(angle), sin(angle)) * (0.9 + target.radius), Config.SOLDIER_SPEED, dt)
	elif unit.attack_timer <= 0.0:
		unit.attack_timer = Config.ATTACK_INTERVAL
		var dealt := _damage(target, Config.TIERS[unit.tier - 1].damage)
		if dealt > 0:
			_wave_fighters[unit.user_id] = true
			_credit(unit, "melee", dealt)
			if target.is_troll:
				target.hit_by[unit.user_id] = true
			_emit("hit", {"unit": unit, "target": target, "pos": target.pos, "amount": dealt})


func _credit(unit: Unit, source: String, dealt: int) -> void:
	if not contribution.has(unit.user_id):
		contribution[unit.user_id] = {"name": unit.display_name, "melee": 0, "ulti": 0}
	contribution[unit.user_id][source] += dealt


# --- Semburan Kuah (GDD §4A) -------------------------------------------------

## Di luar gelombang (troll dari tombol operator) tidak ada anggaran gelombang yang perlu dijaga.
func ulti_allowed() -> bool:
	return phase == Phase.NORMAL or ulti_left >= Config.ULTI_DAMAGE


## True selama prajurit mengumpulkan energi, sehingga ia tidak memukul biasa.
func _update_ulti(unit: Unit) -> bool:
	if unit.ulti_timer > 0:
		unit.ulti_timer -= 1
		if unit.ulti_timer == 0:
			_fire_ulti(unit)
		return true
	if unit.ulti_pending == 0 or tick_count < _ulti_ready_tick or not ulti_allowed() or _ulti_target(unit) == null:
		return false
	unit.ulti_pending -= 1
	unit.ulti_timer = Config.ULTI_CHARGE_TICKS
	_ulti_ready_tick = tick_count + Config.ULTI_COOLDOWN_TICKS
	_emit("ulti_charge", {"unit": unit, "name": unit.display_name})
	return true


## Troll didahulukan, lalu zombie terdekat.
func _ulti_target(unit: Unit) -> Unit:
	var best: Unit = null
	var best_score := INF
	for zombie in zombies:
		var distance := unit.pos.distance_to(zombie.pos)
		if not _in_reach(zombie) or distance > Config.ULTI_LENGTH:
			continue
		var score := distance - (100.0 if zombie.is_troll else 0.0)
		if score < best_score:
			best = zombie
			best_score = score
	return best


## Satu anggaran damage dibagi dari sasaran terdekat. Tidak memberi XP, supaya tingkat tetap dari
## bermain gratis.
func _fire_ulti(unit: Unit) -> void:
	var target := _ulti_target(unit)
	if target == null:
		# Sasaran keburu kalah; ulti dikembalikan dan bisa dipakai lagi.
		unit.ulti_pending = mini(unit.ulti_pending + 1, Config.ULTI_MAX_PENDING)
		return
	var direction := unit.pos.direction_to(target.pos)
	if direction == Vector2.ZERO:
		direction = Vector2.UP
	var lane: Array[Unit] = []
	for zombie in zombies:
		var offset := zombie.pos - unit.pos
		var along := offset.dot(direction)
		if zombie.hp > 0 and along >= -zombie.radius and along <= Config.ULTI_LENGTH \
				and absf(offset.cross(direction)) <= Config.ULTI_HALF_WIDTH + zombie.radius:
			lane.append(zombie)
	lane.sort_custom(func(a: Unit, b: Unit) -> bool:
		return unit.pos.distance_squared_to(a.pos) < unit.pos.distance_squared_to(b.pos))
	_emit("ulti", {"unit": unit, "name": unit.display_name, "pos": unit.pos, "direction": direction})
	var left := Config.ULTI_DAMAGE
	for zombie in lane:
		var dealt := _damage(zombie, left)
		left -= dealt
		if dealt > 0:
			_emit("ulti_hit", {"target": zombie, "pos": zombie.pos, "amount": dealt})
		if left == 0:
			break
	var applied := Config.ULTI_DAMAGE - left
	ulti_left = maxi(0, ulti_left - applied)
	_credit(unit, "ulti", applied)


## Batas kejar menahan prajurit agar tidak lari ke gerbang zombie. Zombie yang sudah menggigit
## tetap boleh diserang walau berdiri sedikit di luar batas itu.
func _in_reach(zombie: Unit) -> bool:
	return zombie.hp > 0 and (zombie.pos.y >= Config.CHASE_LIMIT_Y or zombie.target != null)


func _pick_target(unit: Unit) -> Unit:
	var best: Unit = null
	var best_score := INF
	for zombie in zombies:
		if not _in_reach(zombie):
			continue
		var score := unit.pos.distance_to(zombie.pos) + zombie.attackers * (0.5 if zombie.is_troll else 2.5)
		if zombie == unit.target:
			score -= 1.0 # tidak berganti sasaran untuk selisih kecil
		if score < best_score:
			best = zombie
			best_score = score
	return best


func _update_zombies(dt: float) -> void:
	var gone: Array[Unit] = []
	for zombie in zombies:
		if zombie.hp <= 0:
			if _is_last_slam(zombie):
				_update_troll(zombie, dt)
			continue
		zombie.attack_timer = maxf(0.0, zombie.attack_timer - dt)
		if zombie.state == Unit.State.ZOMBIE_LEAVING:
			if _move(zombie, Vector2(zombie.pos.x, Config.SPAWN_Y), Config.ZOMBIE_SPEED * 3.0, dt):
				gone.append(zombie)
			continue
		if not is_village_open():
			var spot := Vector2(-4.0 + zombie.id % 9, 1.5 + (zombie.id * 7) % 11)
			_move(zombie, spot, Config.ZOMBIE_SPEED * 1.5, dt)
			continue
		if zombie.is_troll:
			_update_troll(zombie, dt)
			continue
		var victim := zombie.target as Unit
		if victim == null or victim.hp <= 0 or zombie.pos.distance_to(victim.pos) > Config.MELEE_RANGE:
			victim = _nearest_soldier(zombie)
			zombie.target = victim
		if victim != null:
			if zombie.attack_timer <= 0.0:
				zombie.attack_timer = Config.ATTACK_INTERVAL
				_damage(victim, Config.ZOMBIE_DAMAGE_SOLDIER)
				_emit("bite", {"unit": zombie})
			continue
		# Barisan belakang tetap bisa memukul tembok saat depan penuh.
		var at_wall := _move(zombie, Vector2(zombie.pos.x, Config.WALL_Y - 0.8), Config.ZOMBIE_SPEED, dt) \
				or zombie.pos.y > Config.WALL_Y - 2.4
		if at_wall and zombie.attack_timer <= 0.0 and wall_hp > 0:
			zombie.attack_timer = Config.ATTACK_INTERVAL
			_hit_wall(Config.ZOMBIE_DAMAGE_WALL)
			_emit("wall_hit", {"unit": zombie, "pos": zombie.pos})
	for zombie in gone:
		zombies.erase(zombie)


## Troll berhenti, memberi aba-aba, lalu menghantam semua prajurit di sekitarnya dan tembok.
func _update_troll(troll: Unit, dt: float) -> void:
	if troll.timer > 0.0:
		troll.timer -= dt
		if troll.timer <= 0.0:
			_slam(troll)
		return
	var near_wall := troll.pos.y > Config.WALL_Y - 2.4
	# Sebelum batas kejar ia belum bertempur, supaya tidak dikalahkan di balik panel atas.
	var victim := _nearest_soldier(troll) if troll.pos.y >= Config.CHASE_LIMIT_Y else null
	troll.target = victim
	# Dihadang pasukan sebelum sampai titik tempurnya: langsung memukul. Tanpa ini pasukan besar
	# mengalahkannya sebelum ia sempat memukul sekali pun.
	var blocked := (victim != null or troll.attackers > 0) and troll.pos.y >= Config.CHASE_LIMIT_Y and troll.attack_timer <= 0.0
	if not blocked and (troll.pos.y < Config.TROLL_FIGHT_Y or (victim == null and not near_wall)):
		_move(troll, Vector2(troll.pos.x, Config.WALL_Y - 1.8), Config.TROLL_SPEED, dt)
	elif troll.attack_timer <= 0.0:
		troll.attack_timer = Config.TROLL_SLAM_INTERVAL
		troll.timer = Config.TROLL_WINDUP
		_emit("troll_windup", {"unit": troll})


## Troll yang kalah saat kepalannya sudah terangkat tetap menghantam sekali, lalu tumbang.
func _is_last_slam(zombie: Unit) -> bool:
	return zombie.is_troll and zombie.hp <= 0 and zombie.timer > 0.0


func _slam(troll: Unit) -> void:
	for soldier in soldiers:
		if soldier.state == Unit.State.FIGHTING and soldier.pos.distance_to(troll.pos) <= Config.TROLL_SLAM_RADIUS:
			var dealt := _damage(soldier, Config.TROLL_DAMAGE_SOLDIER)
			if dealt > 0:
				_emit("slam_hit", {"target": soldier, "pos": soldier.pos, "amount": dealt})
	if troll.pos.y > Config.WALL_Y - 2.4 and wall_hp > 0:
		_hit_wall(Config.TROLL_DAMAGE_WALL)
	_emit("slam", {"unit": troll, "pos": troll.pos})


func _nearest_soldier(zombie: Unit) -> Unit:
	var best: Unit = null
	var best_distance := Config.TROLL_SLAM_RADIUS if zombie.is_troll else Config.MELEE_RANGE
	for soldier in soldiers:
		if soldier.state != Unit.State.FIGHTING or soldier.hp <= 0:
			continue
		var distance := zombie.pos.distance_to(soldier.pos)
		if distance <= best_distance:
			best = soldier
			best_distance = distance
	return best


func _damage(unit: Unit, amount: int) -> int:
	if tick_count <= unit.shield_until:
		return 0
	var dealt := mini(amount, unit.hp)
	unit.hp -= dealt
	return dealt


func _remove_dead() -> void:
	for i in range(zombies.size() - 1, -1, -1):
		if zombies[i].hp <= 0 and not _is_last_slam(zombies[i]):
			kills += 1
			# Putuskan rujukan silang agar objeknya dibebaskan.
			zombies[i].target = null
			_emit("zombie_down", {"pos": zombies[i].pos, "troll": zombies[i].is_troll})
			var troll_fighters := zombies[i].hit_by
			zombies.remove_at(i)
			for user_id in troll_fighters:
				_award(user_id, Config.XP_TROLL)
	for i in range(soldiers.size() - 1, -1, -1):
		var soldier := soldiers[i]
		if soldier.hp <= 0:
			_release_target(soldier)
			_user_units.erase(soldier.user_id)
			_cooldowns[soldier.user_id] = time + Config.REJOIN_COOLDOWN
			_emit("soldier_down", {"pos": soldier.pos, "name": soldier.display_name})
			soldiers.remove_at(i)


func _release_target(unit: Unit) -> void:
	if unit.target != null:
		(unit.target as Unit).attackers -= 1
		unit.target = null


func _move(unit: Unit, goal: Vector2, speed: float, dt: float) -> bool:
	unit.pos = unit.pos.move_toward(goal, speed * dt)
	return unit.pos.distance_squared_to(goal) < 0.0001


# --- Duo Kakek -------------------------------------------------------------

## Jatah damage disebar sepanjang gelombang, supaya kakek tidak menghabiskannya di awal lalu diam.
## Saat zombie sudah di tembok, mereka melempar secepat mungkin.
func throw_gap() -> int:
	if phase != Phase.UNDER_ATTACK:
		return Config.THROW_INTERVAL_TICKS
	for zombie in zombies:
		if zombie.hp > 0 and zombie.pos.y > Config.WALL_Y - 2.4:
			return Config.THROW_INTERVAL_TICKS
	var enemy_hp := wave_to_spawn * Config.ZOMBIE_HP + trolls_to_spawn * Config.TROLL_HP
	for zombie in zombies:
		enemy_hp += zombie.hp
	var fighters := maxi(1, soldiers.size())
	var seconds_left := maxf(wave_to_spawn * _spawn_interval() + 10.0, enemy_hp * Config.ATTACK_INTERVAL / (fighters * Config.TIERS[0].damage))
	var throws := maxf(1.0, float(like_engine.wave_budget) / Config.THROW_SMALL)
	return clampi(roundi(seconds_left / Config.TICK / throws), Config.THROW_INTERVAL_TICKS, Config.THROW_MAX_GAP_TICKS)


func _update_throws() -> void:
	var gap := throw_gap()
	if tick_count - _throw_tick < gap:
		return
	var target := _front_zombie()
	if target == null:
		return
	var packet := like_engine.take_packet(Config.THROW_DAMAGE_CAP if gap <= Config.THROW_INTERVAL_TICKS else Config.THROW_SMALL)
	if packet == 0:
		return
	_throw_tick = tick_count
	_projectiles.append({
		"packet": packet, "wave_id": like_engine.wave_id,
		"land_tick": tick_count + Config.THROW_FLIGHT_TICKS, "target": target,
	})
	_emit("throw", {"grandpa": _next_grandpa, "target": target, "pos": target.pos, "packet": packet})
	_next_grandpa = 1 - _next_grandpa


func _front_zombie() -> Unit:
	var best: Unit = null
	for zombie in zombies:
		if _in_reach(zombie) and (best == null or zombie.pos.y > best.pos.y):
			best = zombie
	return best


func _update_projectiles() -> void:
	for i in range(_projectiles.size() - 1, -1, -1):
		var projectile := _projectiles[i]
		if projectile.land_tick > tick_count:
			continue
		_projectiles.remove_at(i)
		var applied := 0
		# Setelah kampung runtuh, lemparan yang masih melayang kembali ke cadangan.
		if is_village_open():
			applied = _apply_throw(projectile.packet, projectile.target)
		like_engine.settle(projectile.packet, applied, projectile.wave_id)


func _apply_throw(packet: int, target: Unit) -> int:
	var center := target.pos
	var left := packet
	var candidates: Array[Unit] = [target]
	for zombie in zombies:
		if zombie != target and zombie.pos.distance_to(center) <= Config.THROW_SPLASH_RADIUS:
			candidates.append(zombie)
	for zombie in candidates:
		var dealt := _damage(zombie, left)
		left -= dealt
		if dealt > 0:
			_emit("throw_hit", {"target": zombie, "pos": zombie.pos, "amount": dealt})
		if left == 0:
			break
	return packet - left


# --- Tembok, gelombang, runtuh ---------------------------------------------

func _hit_wall(amount: int) -> void:
	_wave_wall_loss += mini(amount, wall_hp)
	wall_hp = maxi(0, wall_hp - amount)
	_wall_quiet = 0.0
	_regen_timer = 0.0


func _update_wall(dt: float) -> void:
	if wall_hp == 0:
		_collapse()
		return
	_wall_quiet += dt
	if wall_hp < Config.WALL_HP and _wall_quiet > Config.WALL_REGEN_DELAY:
		_regen_timer += dt
		if _regen_timer >= 1.0 - 0.001:
			_regen_timer = 0.0
			@warning_ignore("integer_division")
			wall_hp = mini(Config.WALL_HP, wall_hp + Config.WALL_HP * Config.WALL_REGEN_PERCENT / 100)
	if phase in [Phase.UNDER_ATTACK, Phase.CRITICAL]:
		var critical := wall_hp * 100 <= Config.WALL_HP * Config.WALL_CRITICAL_PERCENT
		if critical != (phase == Phase.CRITICAL):
			_set_phase(Phase.CRITICAL if critical else Phase.UNDER_ATTACK)


func _check_wave_end() -> void:
	if phase not in [Phase.UNDER_ATTACK, Phase.CRITICAL] or enemies_left() > 0:
		return
	like_engine.end_wave()
	best_wave = maxi(best_wave, wave_number)
	var step := difficulty.record_win((time - _wave_started) / _wave_time_budget, float(_wave_wall_loss) / Config.WALL_HP)
	_emit("wave_won", {"wave": wave_number, "harder": step > 0})
	for user_id in _wave_fighters:
		if profiles.has(user_id):
			profiles[user_id].waves += 1
		_award(user_id, Config.XP_FIGHT + Config.XP_WIN)
	_wave_fighters.clear()
	wave_number += 1
	_set_phase(Phase.NORMAL)


func _collapse() -> void:
	like_engine.end_wave()
	wave_to_spawn = 0
	trolls_to_spawn = 0
	for zombie in zombies:
		zombie.target = null
		zombie.timer = 0.0
		zombie.attackers = 0
	for soldier in soldiers:
		soldier.target = null
		_user_units.erase(soldier.user_id)
	soldiers.clear()
	for unit in base:
		_user_units.erase(unit.user_id)
	base.clear()
	ulti_left = 0
	for user_id in _wave_fighters:
		_award(user_id, Config.XP_FIGHT)
	_wave_fighters.clear()
	difficulty.reset()
	# Pelanggan yang belum bertempur kembali ke depan antrean, urutannya tetap.
	var back_to_queue: Array[Dictionary] = []
	for unit in customers:
		_user_units.erase(unit.user_id)
		if blocked_users.has(unit.user_id):
			continue
		_pending_users[unit.user_id] = true
		back_to_queue.append({"user_id": unit.user_id, "name": unit.display_name, "gift_look": unit.gift_look or unit.gift_timer > 0.0})
	customers.clear()
	# Yang menunggu maju ikut antre; semua orang mulai lagi dari pesan bakso.
	for entry in returning:
		entry.erase("unit")
		_pending_users[entry.user_id] = true
	pending = back_to_queue + pending + returning
	returning = []
	resting.clear()
	_cooldowns.clear()
	_shield_ready.clear()
	_set_phase(Phase.COLLAPSED)


func _update_hideout() -> void:
	if phase_time + Config.EVACUATE_TIME >= Config.RAID_TIME:
		for zombie in zombies:
			zombie.state = Unit.State.ZOMBIE_LEAVING
	if zombies.is_empty():
		_set_phase(Phase.ALL_CLEAR)


func _finish_rebuild() -> void:
	rebirths += 1
	wave_number = 1
	wall_hp = Config.WALL_HP
	_wall_quiet = 0.0
	_set_phase(Phase.NORMAL)


func _emit(type: String, data := {}) -> void:
	# Tanpa tampilan (uji headless) daftar ini tidak boleh tumbuh terus.
	if fx.size() >= 2000:
		fx.clear()
	data["type"] = type
	fx.append(data)
