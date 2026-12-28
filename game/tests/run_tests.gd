extends SceneTree
## Uji aturan tanpa tampilan:
## godot --headless --path game --script res://tests/run_tests.gd

const Config := preload("res://core/config.gd")
const Difficulty := preload("res://core/difficulty.gd")
const GameSim := preload("res://core/game_sim.gd")
const LikeEngine := preload("res://core/like_engine.gd")
const NameFilter := preload("res://core/name_filter.gd")
const Narrator := preload("res://core/narrator.gd")
const OrderConfirm := preload("res://view/order_confirm.gd")
const ProgressStore := preload("res://core/progress_store.gd")
const Quality := preload("res://view/quality.gd")
const Simulator := preload("res://adapters/simulator.gd")
const Unit := preload("res://core/unit.gd")

var _checks := 0
var _failures := 0
var _current := ""


func _init() -> void:
	for method in get_method_list():
		if str(method.name).begins_with("test_"):
			_current = method.name
			var before := _failures
			call(method.name)
			print("%s %s" % ["LULUS" if _failures == before else "GAGAL", _current])
	print("%d pemeriksaan, %d gagal" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("  %s: %s" % [_current, message])


func equal(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (dapat %s, harusnya %s)" % [message, actual, expected])


func run(sim: GameSim, seconds: float) -> void:
	for i in roundi(seconds / Config.TICK):
		sim.tick()


func run_until(sim: GameSim, phase: GameSim.Phase, limit: float) -> bool:
	for i in roundi(limit / Config.TICK):
		if sim.phase == phase:
			return true
		sim.tick()
	return sim.phase == phase


func join(sim: GameSim, source: Simulator, count: int) -> void:
	for i in count:
		sim.submit_event(source.chat(source.new_viewer()))


func test_one_avatar_per_user() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var person := source.new_viewer()
	var event := source.chat(person)
	equal(sim.submit_event(event), "accepted", "komentar pertama")
	equal(sim.submit_event(event), "duplicate", "ID event sama")
	equal(sim.submit_event(source.chat(person)), "active", "komentar kedua")
	run(sim, 5)
	equal(sim.submit_event(source.chat(person)), "active", "komentar saat sudah masuk")
	equal(sim.customers.size() + sim.soldiers.size() + sim.pending.size(), 1, "jumlah avatar")


func test_customer_becomes_soldier() -> void:
	var sim := GameSim.new()
	sim.waves_enabled = false
	var source := Simulator.new()
	join(sim, source, 1)
	var seen := {}
	for i in 300:
		sim.tick()
		for unit in sim.customers + sim.soldiers:
			seen[unit.state] = true
	for state in [Unit.State.QUEUED, Unit.State.ORDERING, Unit.State.EATING, Unit.State.MUTATING,
			Unit.State.DEPLOYING, Unit.State.FIGHTING]:
		check(seen.has(state), "state %s tidak dilewati" % Unit.State.keys()[state])
	equal(sim.soldiers[0].display_name, "Akbar", "nama prajurit")


func test_invalid_events_rejected() -> void:
	var sim := GameSim.new()
	equal(sim.submit_event({}), "invalid", "event kosong")
	equal(sim.submit_event({"id": "a", "type": "like", "user_id": "u", "count": -5}), "invalid", "like negatif")
	equal(sim.submit_event({"id": "b", "type": "like", "user_id": "u", "count": 2000000}), "invalid", "like terlalu besar")
	equal(sim.submit_event({"id": "c", "type": "chat", "user_id": "u", "text": "halo"}), "ignored", "bukan pesanan")
	equal(sim.like_engine.accepted_likes, 0, "like tidak bertambah")


func test_names_are_filtered() -> void:
	equal(NameFilter.clean("Budi", "u"), "Budi", "nama biasa")
	check(NameFilter.clean("s.l.o.t gacor", "u").begins_with("Pelanggan"), "nama promosi judi")
	check(NameFilter.clean("081234567890", "u").begins_with("Pelanggan"), "nomor telepon")
	check(NameFilter.clean("\u200b\u202e", "u").begins_with("Pelanggan"), "karakter tak terlihat")
	check(NameFilter.clean("NamaYangSangatPanjangSekali", "u").length() <= 14, "panjang nama")


func test_like_ratio_and_remainder() -> void:
	var engine := LikeEngine.new()
	engine.add_likes(13)
	equal([engine.reserve, engine.remainder], [50, 3], "13 like")
	engine.add_likes(7)
	equal([engine.reserve, engine.remainder], [100, 0], "20 like")
	engine.start_wave(1000)
	var throws := 0
	while engine.reserve > 0:
		var packet := engine.take_packet(25)
		engine.settle(packet, packet, engine.wave_id)
		throws += 1
	equal([throws, engine.applied_total], [4, 100], "empat lemparan dasar")
	check(engine.is_balanced(), "neraca")


func test_partial_last_throw() -> void:
	for case in [[10, 15, 0], [6, 19, 4]]:
		var engine := LikeEngine.new()
		engine.add_likes(5)
		engine.start_wave(1000)
		engine.wave_budget = 10
		equal(engine.take_packet(100), 10, "paket sisa jatah")
		engine.settle(10, case[0], engine.wave_id)
		equal([engine.reserve, engine.wave_budget], [case[1], case[2]], "saldo saat kena %d" % case[0])
		equal(engine.take_packet(100), 0, "menunggu kredit baru")
		check(engine.is_balanced(), "neraca")


func test_100k_likes_in_one_event() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var event := source.like(source.new_viewer(), 100000)
	sim.submit_event(event)
	equal(sim.submit_event(event), "duplicate", "event diulang")
	equal(sim.like_engine.reserve, 500000, "cadangan awal")
	run_until(sim, GameSim.Phase.UNDER_ATTACK, 60)
	equal(sim.wave_size * Config.ZOMBIE_HP, 1000, "total HP gelombang")
	var throw_ticks: Array[int] = []
	var hit_total := 0
	sim.fx.clear()
	for i in 600:
		sim.tick()
		for item in sim.fx:
			if item.type == "throw":
				throw_ticks.append(sim.tick_count)
			elif item.type == "throw_hit":
				hit_total += item.amount
				check(item.amount <= 50, "batas per lemparan")
		sim.fx.clear()
		check(sim.like_engine.is_balanced(), "neraca tiap tick")
		if sim.like_engine.wave_applied == 150:
			break
	equal(sim.like_engine.wave_applied, 150, "damage gelombang")
	equal(sim.like_engine.reserve, 499850, "cadangan")
	equal(hit_total, 150, "angka di layar sama dengan damage aktual")
	for i in range(1, throw_ticks.size()):
		check(throw_ticks[i] - throw_ticks[i - 1] >= 5, "maksimal 2 lemparan per detik")
	run(sim, 20)
	check(sim.like_engine.applied_total == 150, "tidak melempar lagi setelah jatah habis")


func test_wall_regeneration() -> void:
	var sim := GameSim.new()
	sim.waves_enabled = false
	sim.wall_hp = 500
	sim._hit_wall(10)
	run(sim, 4.9)
	equal(sim.wall_hp, 490, "belum pulih sebelum 5 detik")
	run(sim, 3.2)
	check(sim.wall_hp >= 510 and sim.wall_hp <= 530, "pulih sekitar 10 per detik: %d" % sim.wall_hp)
	sim._hit_wall(1)
	var hp := sim.wall_hp
	run(sim, 4.9)
	equal(sim.wall_hp, hp, "serangan menghentikan pemulihan")
	run(sim, 120)
	equal(sim.wall_hp, 1000, "berhenti di HP penuh")


func test_free_players_can_win() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	join(sim, source, 10)
	for i in 6000:
		sim.tick()
		if sim.tick_count % 50 == 0:
			for number in range(1, 11):
				sim.submit_event(source.chat(source.viewer(number)))
		if sim.wave_number == 4:
			break
	equal(sim.wave_number, 4, "10 penonton gratis melewati tiga gelombang")
	equal(sim.rebirths, 0, "tanpa runtuh")


func test_collapse_and_rebuild() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	sim.submit_event(source.like(source.new_viewer(), 7))
	check(run_until(sim, GameSim.Phase.COLLAPSED, 600), "kampung tanpa penonton runtuh")
	equal(sim.wall_hp, 0, "HP tembok saat runtuh")
	equal(sim.submit_event(source.chat(source.new_viewer())), "accepted", "pesanan saat runtuh diterima")
	var reserve := sim.like_engine.reserve
	check(run_until(sim, GameSim.Phase.HIDEOUT, 20), "bersembunyi")
	while sim.phase == GameSim.Phase.HIDEOUT:
		check(sim.wall_hp == 0, "tidak pulih setelah runtuh")
		sim.tick()
	equal(sim.phase, GameSim.Phase.ALL_CLEAR, "fase sesudah sembunyi")
	equal(sim.zombies.size(), 0, "zombie habis sebelum keluar")
	check(run_until(sim, GameSim.Phase.NORMAL, 60), "bangun kembali otomatis")
	equal([sim.wall_hp, sim.wave_number, sim.rebirths], [1000, 1, 1], "kembali ke awal")
	equal(sim.like_engine.reserve, reserve, "cadangan like tetap")
	run(sim, 15)
	equal(sim.customers.size() + sim.soldiers.size(), 1, "pesanan saat runtuh dilayani")


func test_viewers_drop_to_zero() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	join(sim, source, 100)
	run(sim, 1)
	# Tidak ada komentar atau like lagi. Permainan harus runtuh dan pulih sendiri.
	check(run_until(sim, GameSim.Phase.COLLAPSED, 7200), "akhirnya runtuh")
	print("  runtuh pada gelombang %d, %.0f detik" % [sim.wave_number, sim.time])
	check(run_until(sim, GameSim.Phase.NORMAL, 200), "pulih tanpa operator")
	equal(sim.wave_number, 1, "kembali ke gelombang 1")


func test_gift_is_visual_only() -> void:
	var sim := GameSim.new()
	sim.waves_enabled = false
	var source := Simulator.new()
	var person := source.new_viewer()
	sim.submit_event(source.chat(person))
	run(sim, 30)
	var event := source.gift(person)
	sim.submit_event(event)
	equal(sim.submit_event(event), "duplicate", "gift diulang")
	var soldier := sim.soldiers[0]
	check(soldier.gift_timer > 0.0 and not soldier.gift_look, "animasi berjalan sebelum tampilan berubah")
	equal(soldier.state, Unit.State.FIGHTING, "tetap bertempur selama animasi")
	run(sim, 2)
	check(soldier.gift_look and soldier.gift_timer == 0.0, "tampilan baru setelah animasi")
	equal([soldier.hp, soldier.max_hp, sim.soldiers.size()], [100, 100, 1], "statistik tetap")


func test_gift_reports_queue_status() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	join(sim, source, Config.MAX_PENDING)
	sim.fx.clear()
	equal(sim.submit_event(source.gift(source.new_viewer())), "full", "gift penonton baru saat penuh")
	equal(sim.pending.size(), Config.MAX_PENDING, "antrean tidak bertambah")
	equal(sim.fx.map(func(item: Dictionary) -> String: return item.type), ["gift", "notice"], "ucapan dan status terpisah")
	equal(sim.submit_event(source.gift(source.viewer(1))), "accepted", "gift penonton yang sudah antre")
	check(sim.pending[0].gift_look, "reaksi visual untuk yang sudah antre")


func test_gift_during_cooldown() -> void:
	var sim := GameSim.new()
	sim.waves_enabled = false
	var source := Simulator.new()
	var person := source.new_viewer()
	sim.submit_event(source.chat(person))
	run(sim, 30)
	sim.soldiers[0].hp = 0
	run(sim, 0.1)
	equal(sim.submit_event(source.gift(person)), "cooldown", "gift saat masa tunggu")
	run(sim, 11)
	equal(sim.submit_event(source.gift(person)), "accepted", "gift setelah masa tunggu")


func test_likes_after_wave_limit_are_saved() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var person := source.new_viewer()
	sim.submit_event(source.like(person, 100000))
	run_until(sim, GameSim.Phase.UNDER_ATTACK, 60)
	for i in 600:
		if sim.grandpas_resting():
			break
		sim.tick()
	check(sim.grandpas_resting(), "status istirahat setelah 150 damage")
	sim.submit_event(source.like(person, 7))
	equal([sim.like_engine.accepted_likes, sim.like_engine.reserve, sim.like_engine.remainder],
			[100007, 499875, 2], "like baru tersimpan")
	run(sim, 5)
	equal(sim.like_engine.applied_total, 150, "batas gelombang tetap")


func test_caps_hold_under_load() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var full := 0
	for i in 1000:
		if sim.submit_event(source.chat(source.new_viewer())) == "full":
			full += 1
	equal(full, 500, "antrean penuh diberi tahu")
	for i in 3000:
		sim.tick()
		check(sim.soldiers.size() <= Config.MAX_SOLDIERS and sim.zombies.size() <= Config.MAX_ZOMBIES
				and sim.customers.size() <= Config.MAX_VISIBLE_CUSTOMERS, "batas unit")


func test_troll_appears_in_medium_and_heavy_waves() -> void:
	for case in [[1, 0], [2, 0], [3, 1], [4, 1], [6, 3]]:
		var sim := GameSim.new()
		sim.wave_number = case[0]
		sim.start_wave_now()
		var trolls := 0
		sim.fx.clear()
		for i in 900:
			sim.tick()
			if sim.phase == GameSim.Phase.NORMAL:
				break
			for item in sim.fx:
				if item.type == "troll":
					trolls += 1
			sim.fx.clear()
			sim.wall_hp = Config.WALL_HP
			for zombie in sim.zombies:
				zombie.pos.y = minf(zombie.pos.y, -10.0)
				if not zombie.is_troll or sim.tick_count % 100 == 0:
					zombie.hp = 0
		equal(trolls, case[1], "jumlah troll di gelombang %d" % case[0])


func test_troll_slam_warns_then_hits_area() -> void:
	var sim := GameSim.new()
	sim.waves_enabled = false
	var troll := sim.add_troll()
	troll.pos = Vector2(0, -5)
	var near := sim.add_test_soldier("a", "A", Vector2(1, -4))
	var other := sim.add_test_soldier("b", "B", Vector2(-1, -4))
	run(sim, 0.5)
	check(troll.timer > 0.0, "aba-aba sebelum hantaman")
	equal(near.hp, 100, "belum ada damage saat aba-aba")
	run(sim, 0.7)
	equal([near.hp, other.hp], [80, 80], "hantaman mengenai semua di sekitar")


func test_troll_breaks_wall_at_gdd_rate() -> void:
	var sim := GameSim.new()
	sim.waves_enabled = false
	var troll := sim.add_troll()
	troll.pos = Vector2(0, -2)
	run(sim, 30)
	check(sim.wall_hp >= 340 and sim.wall_hp <= 460, "sekitar 20 per detik: %d" % sim.wall_hp)


func test_like_budget_includes_troll() -> void:
	var sim := GameSim.new()
	sim.wave_number = 3
	sim.start_wave_now()
	equal(sim.like_engine.wave_budget, (10 * 100 + 1500) * 15 / 100, "jatah kakek termasuk HP troll")


func test_troll_slam_edge() -> void:
	var sim := GameSim.new()
	sim.waves_enabled = false
	var troll := sim.add_troll()
	troll.pos = Vector2(0, -4)
	var inside := sim.add_test_soldier("a", "A", Vector2(-Config.TROLL_SLAM_RADIUS + 0.01, -4))
	var outside := sim.add_test_soldier("b", "B", Vector2(Config.TROLL_SLAM_RADIUS + 0.01, -4))
	var start := troll.pos
	run(sim, 1.2)
	equal(troll.pos, start, "pusat area tidak bergeser selama aba-aba")
	equal([inside.hp, outside.hp], [80, 100], "hanya prajurit di dalam batas yang kena")


## Dua prajurit dari ID berbeda, tanpa gelombang.
func _shield_pair(sim: GameSim, source: Simulator) -> Array[Unit]:
	sim.waves_enabled = false
	var pair: Array[Unit] = []
	for i in 2:
		var person := source.new_viewer()
		pair.append(sim.add_test_soldier(person.user_id, person.name, Vector2(-2 + i * 4, -3)))
	return pair


func test_shield_on_twentieth_unique_like() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var pair := _shield_pair(sim, source)
	var first := source.like(source.viewer(1), 19)
	equal(sim.submit_event(first), "accepted", "19 like")
	equal(sim.submit_event(first), "duplicate", "ID event sama")
	equal([pair[0].shield_likes, sim.shield_ticks_left(pair[0])], [19, 0], "event ganda tidak menambah progres")
	sim.submit_event(source.like(source.viewer(1), 1))
	equal([sim.shield_ticks_left(pair[0]), sim.shield_ticks_left(pair[1])], [30, 0], "hanya A berperisai")
	equal([pair[0].shield_likes, pair[1].shield_likes], [0, 0], "progres A kembali ke 0, B tidak berubah")
	equal([sim.like_engine.accepted_likes, sim.like_engine.reserve], [20, 100], "saldo komunitas dihitung sekali")


func test_shield_blocks_three_seconds_of_all_damage() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var pair := _shield_pair(sim, source)
	sim.submit_event(source.like(source.viewer(1), 20))
	# Setiap tick kedua prajurit dipukul 1 HP lewat jalur damage yang sama dengan zombie dan troll.
	for i in 30:
		sim.tick()
		sim._damage(pair[0], 1)
		sim._damage(pair[1], 1)
	equal([pair[0].hp, pair[1].hp], [100, 70], "3 detik tanpa damage hanya untuk A")
	sim.tick()
	sim._damage(pair[0], 1)
	equal(pair[0].hp, 99, "damage kembali setelah 3 detik")


func test_shield_blocks_bite_and_slam() -> void:
	for use_troll in [false, true]:
		var sim := GameSim.new()
		var source := Simulator.new()
		var pair := _shield_pair(sim, source)
		pair[0].pos = Vector2(-0.8, -4)
		pair[1].pos = Vector2(0.8, -4)
		if use_troll:
			sim.add_troll().pos = Vector2(0, -5)
		else:
			sim.add_zombie(Vector2(-0.8, -5)).hp = 1000
			sim.add_zombie(Vector2(0.8, -5)).hp = 1000
		sim.submit_event(source.like(source.viewer(1), 20))
		run(sim, 2.5)
		equal(pair[0].hp, 100, "A terlindung, troll %s" % use_troll)
		check(pair[1].hp < 100, "B tetap terluka, troll %s" % use_troll)
		run(sim, 5)
		check(pair[0].hp < 100, "A terluka lagi setelah perisai habis, troll %s" % use_troll)


func test_shield_cooldown_from_activation() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var pair := _shield_pair(sim, source)
	# Kiriman besar: satu perisai saja dan tidak ada sisa progres.
	sim.submit_event(source.like(source.viewer(1), 65))
	equal([sim.shield_ticks_left(pair[0]), pair[0].shield_likes], [30, 0], "kiriman 65 like")
	run(sim, 29.9)
	sim.submit_event(source.like(source.viewer(1), 20))
	equal([sim.shield_ticks_left(pair[0]), pair[0].shield_likes], [0, 0], "belum boleh pada 29,9 detik")
	equal([sim.like_engine.accepted_likes, sim.like_engine.reserve], [85, 425], "like saat jeda tetap untuk kakek")
	run(sim, 0.1)
	sim.submit_event(source.like(source.viewer(1), 19))
	equal(pair[0].shield_likes, 19, "progres mulai dari 0 pada 30 detik")
	sim.submit_event(source.like(source.viewer(1), 1))
	equal(sim.shield_ticks_left(pair[0]), 30, "perisai kedua")


func test_shield_after_death_and_reorder() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var pair := _shield_pair(sim, source)
	sim.submit_event(source.like(source.viewer(2), 15))
	sim.submit_event(source.like(source.viewer(1), 20))
	pair[0].hp = 0
	pair[1].hp = 0
	run(sim, 0.1)
	sim.submit_event(source.like(source.viewer(2), 5))
	run(sim, 10.2)
	for number in [1, 2]:
		equal(sim.submit_event(source.chat(source.viewer(number))), "accepted", "pesan ulang")
	while sim.time < 29.0 and (sim.soldiers.size() < 2 or sim.soldiers[0].state != Unit.State.FIGHTING
			or sim.soldiers[1].state != Unit.State.FIGHTING):
		sim.tick()
	check(sim.time < 29.0, "keduanya kembali bertempur sebelum masa jeda habis")
	for unit in sim.soldiers:
		equal([unit.shield_likes, sim.shield_ticks_left(unit)], [0, 0], "avatar baru mulai dari 0")
	sim.submit_event(source.like(source.viewer(1), 20))
	equal(sim.shield_ticks_left(sim._user_units["sim-user-1"]), 0, "jeda A tidak hilang karena gugur")
	sim.submit_event(source.like(source.viewer(2), 20))
	equal(sim.shield_ticks_left(sim._user_units["sim-user-2"]), 30, "B belum pernah berperisai, jadi boleh")


func test_shield_needs_fighting_soldier_and_user_id() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	sim.waves_enabled = false
	join(sim, source, 1)
	while sim.soldiers.is_empty() or sim.soldiers[0].state != Unit.State.FIGHTING:
		sim.submit_event(source.like(source.viewer(1), 1))
		sim.tick()
	equal(sim.soldiers[0].shield_likes, 0, "like sebelum bertempur tidak mengisi perisai")
	var before := sim.like_engine.accepted_likes
	equal(sim.submit_event({"id": "agregat", "type": "like", "user_id": "", "count": 40}), "accepted", "like tanpa ID pemain")
	equal([sim.like_engine.accepted_likes - before, sim.soldiers[0].shield_likes], [40, 0], "hanya untuk kakek")
	equal(sim.submit_event({"id": "x", "type": "chat", "user_id": "", "text": "bakso"}), "invalid", "pesanan tanpa ID pemain")


func test_collapse_and_new_session_clear_shield() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var pair := _shield_pair(sim, source)
	sim.submit_event(source.like(source.viewer(1), 20))
	sim.submit_event(source.like(source.viewer(2), 12))
	sim.break_wall()
	sim.tick()
	equal(sim.phase, GameSim.Phase.COLLAPSED, "runtuh")
	equal(sim.shield_cooldown_ticks("sim-user-1"), 0, "jeda dihapus")
	check(run_until(sim, GameSim.Phase.NORMAL, 120), "dibangun kembali")
	equal(sim.like_engine.accepted_likes, 32, "saldo komunitas tidak hilang")
	var again := sim.add_test_soldier("sim-user-2", "Sari", Vector2(0, -3))
	equal(again.shield_likes, 0, "progres dihapus")
	var fresh := GameSim.new()
	var fresh_source := Simulator.new()
	var fresh_pair := _shield_pair(fresh, fresh_source)
	equal([fresh_pair[0].shield_likes, fresh.shield_cooldown_ticks("sim-user-1")], [0, 0], "sesi baru")
	fresh.submit_event(fresh_source.like(fresh_source.viewer(1), 20))
	equal(fresh.shield_ticks_left(fresh_pair[0]), 30, "sesi baru langsung bisa")


func test_comments_are_filtered() -> void:
	for text in Simulator.COMMENTS:
		check(NameFilter.clean_comment(text) != "", "komentar biasa ditolak: %s" % text)
	for text in Simulator.BAD_COMMENTS:
		equal(NameFilter.clean_comment(text), "", "komentar kotor")
	for text in ["s l o t gacor", "J.U.D.I online", "4njing", "aaanjiiing", "wa 0812", "lihat www situs", "@akun_lain",
			"http situs", "a".repeat(81), "", "  ", "\u202e", "???", "0812-3456"]:
		equal(NameFilter.clean_comment(text), "", "harus ditolak: %s" % text)
	for text in ["ayo maju di depan", "kasur dan asuransi", "zombie mati semua", "aku dari Bekasi", "level 12 keren"]:
		equal(NameFilter.clean_comment(text), text, "komentar wajar")
	equal(NameFilter.clean_comment("mantap 🔥🔥 <b>pak</b>"), "", "tanda miring ditolak")
	equal(NameFilter.clean_comment("mantap 🔥 pak"), "mantap pak", "emoji dilepas")
	for person_name in Simulator.NAMES:
		equal(NameFilter.clean(person_name, "u"), person_name, "nama sintetis")


func test_comment_event_does_not_join() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	equal(sim.submit_event(source.chat(source.new_viewer(), "semangat!")), "ignored", "komentar biasa")
	equal([sim.fx.size(), sim.fx[0].type, sim.fx[0].text], [1, "comment", "semangat!"], "komentar diteruskan")
	sim.fx.clear()
	sim.submit_event(source.chat(source.viewer(1), "main judi yuk"))
	equal(sim.fx.size(), 0, "komentar kotor tidak diteruskan")
	equal(sim.pending.size(), 0, "tidak masuk antrean")


func test_tiers_open_with_free_xp() -> void:
	var sim := GameSim.new()
	var soldier := sim.add_test_soldier("a", "Akbar", Vector2(0, -3))
	for case in [[0, 1], [29, 1], [30, 2], [79, 2], [80, 3], [5000, 3]]:
		sim.profiles["a"].xp = case[0]
		equal(sim.tier_of("a"), case[1], "tingkat pada %d XP" % case[0])
	equal(sim.tier_of("belum_ada"), 1, "pemain baru")
	sim.profiles["a"].xp = 20
	soldier.hp = 60
	sim._award("a", 10)
	equal([soldier.tier, soldier.max_hp, soldier.hp], [2, 140, 100], "naik tingkat tanpa sembuh penuh")
	sim.profiles["a"].xp = 80
	sim._award("a", 0)
	equal([soldier.tier, soldier.max_hp, soldier.hp], [3, 180, 140], "Berserker")


func test_tier_damage() -> void:
	for tier in [1, 2, 3]:
		var sim := GameSim.new()
		sim.waves_enabled = false
		sim.add_test_soldier("a", "Akbar", Vector2(0, -3), tier)
		var zombie := sim.add_zombie(Vector2(0, -4))
		sim.tick()
		equal(zombie.max_hp - zombie.hp, [10, 14, 18][tier - 1], "satu pukulan tingkat %d" % tier)


func test_xp_only_for_fighters() -> void:
	var sim := GameSim.new()
	sim.add_test_soldier("petarung", "Akbar", Vector2(0, -3))
	sim._profile("penonton", "Sari")
	sim.start_wave_now()
	sim.wave_to_spawn = 0
	sim.add_zombie(Vector2(0, -4)).hp = 10
	run(sim, 1)
	equal(sim.phase, GameSim.Phase.NORMAL, "gelombang selesai")
	equal([sim.profiles["petarung"].xp, sim.profiles["petarung"].waves], [20, 1], "ikut bertempur dan menang")
	equal(sim.profiles["penonton"].xp, 0, "tidak ikut bertempur")


func test_troll_xp_and_collapse_keep_progress() -> void:
	var sim := GameSim.new()
	sim.add_test_soldier("a", "Akbar", Vector2(0, -3))
	sim.start_wave_now()
	var troll := sim.add_troll()
	troll.pos = Vector2(0, -4)
	troll.hp = 10
	run(sim, 0.5)
	equal(sim.profiles["a"].xp, 20, "ikut mengalahkan troll")
	sim.break_wall()
	sim.tick()
	equal(sim.phase, GameSim.Phase.COLLAPSED, "runtuh")
	equal(sim.profiles["a"].xp, 30, "ikut bertempur walau kalah")
	equal(sim.tier_of("a"), 2, "tingkat tidak hilang saat runtuh")


func test_reordered_soldier_uses_unlocked_tier() -> void:
	var sim := GameSim.new()
	sim.waves_enabled = false
	var source := Simulator.new()
	var person := source.new_viewer()
	sim._profile(person.user_id, person.name).xp = 80
	sim.submit_event(source.chat(person))
	run(sim, 25)
	equal([sim.soldiers[0].tier, sim.soldiers[0].hp], [3, 180], "langsung Berserker")
	equal(sim.profiles[person.user_id].bowls, 1, "jumlah mangkuk")


func test_gift_never_changes_tier_or_xp() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var person := source.new_viewer()
	var soldier := sim.add_test_soldier(person.user_id, person.name, Vector2(0, -3))
	for i in 5:
		sim.submit_event(source.gift(person))
		run(sim, 2)
	equal([soldier.tier, soldier.max_hp, sim.profiles[person.user_id].xp, sim.difficulty.percent], [1, 100, 0, 100], "gift hanya visual")
	check(soldier.gift_look, "tampilan berubah")


func test_difficulty_steps() -> void:
	var difficulty := Difficulty.new()
	equal(difficulty.record_win(0.39, 0.09), 20, "menang mudah")
	difficulty.reset()
	equal(difficulty.record_win(0.39, 0.1), 10, "tembok rusak 10%")
	difficulty.reset()
	equal(difficulty.record_win(0.71, 0.0), 0, "menang lambat")
	equal(difficulty.record_win(5.0, 0.99), 0, "menang susah tidak menurunkan")
	equal(difficulty.percent, 100, "tetap")
	difficulty.reset()
	for i in 20:
		difficulty.record_win(0.1, 0.0)
	equal(difficulty.percent, Config.DIFFICULTY_MAX_PERCENT, "batas atas")
	# Rata-rata tiga gelombang: satu gelombang mudah tidak langsung menaikkan setelah dua yang susah.
	difficulty.reset()
	difficulty.record_win(1.0, 0.5)
	difficulty.record_win(1.0, 0.5)
	equal(difficulty.record_win(0.1, 0.0), 0, "rata-rata")


func test_difficulty_changes_next_wave_only() -> void:
	var sim := GameSim.new()
	sim.start_wave_now()
	sim.difficulty.percent = 150
	equal(sim.wave_size, 10, "gelombang berjalan tidak berubah")
	sim._set_phase(GameSim.Phase.NORMAL)
	sim.wave_number = 4
	sim._start_wave()
	equal([sim.wave_size, sim.trolls_to_spawn], [36, 1], "gelombang berikutnya")
	equal(sim.add_zombie(Vector2.ZERO).max_hp, 100, "HP zombie tetap")


func test_difficulty_survives_viewer_loss_until_collapse() -> void:
	var sim := GameSim.new(3)
	var source := Simulator.new()
	join(sim, source, 20)
	run(sim, 90)
	var reached := sim.difficulty.percent
	check(reached > 100, "naik setelah menang mudah")
	# Tidak ada komentar atau like lagi.
	while sim.phase != GameSim.Phase.COLLAPSED and sim.time < 1200.0:
		check(sim.difficulty.percent >= reached, "tidak turun saat penonton pergi")
		reached = sim.difficulty.percent
		sim.tick()
	equal(sim.phase, GameSim.Phase.COLLAPSED, "akhirnya runtuh")
	equal(sim.difficulty.percent, 100, "kembali ke awal setelah runtuh")


func test_host_stop_and_gift_toggle() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var person := source.new_viewer()
	sim.accepting = false
	var like := source.like(person, 20)
	equal(sim.submit_event(like), "closed", "siaran dihentikan")
	equal(sim.like_engine.accepted_likes, 0, "like tidak dihitung")
	sim.accepting = true
	equal(sim.submit_event(like), "accepted", "dibuka lagi")
	sim.gift_enabled = false
	equal(sim.submit_event(source.gift(person)), "ignored", "GIFT_OFF")
	equal(sim.pending.size(), 0, "gift tidak memasukkan ke antrean")


func test_host_block() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	var active := source.new_viewer()
	var waiting := source.new_viewer()
	var soldier := sim.add_test_soldier(active.user_id, active.name, Vector2(0, -3))
	sim.submit_event(source.chat(waiting))
	sim.block_user(active.user_id)
	sim.block_user(waiting.user_id)
	equal(soldier.display_name, NameFilter.neutral(active.user_id), "nama prajurit diganti")
	equal(sim.pending.size(), 0, "keluar dari antrean")
	equal(sim.submit_event(source.like(active, 20)), "blocked", "like ditolak")
	equal(sim.submit_event(source.chat(waiting)), "blocked", "pesanan ditolak")
	sim.unblock_user(waiting.user_id)
	equal(sim.submit_event(source.chat(waiting)), "accepted", "blokir dibuka")


## Menjalankan narator sampai ada kalimat atau waktu habis.
func _next_line(narrator: Narrator, seconds: float) -> String:
	for i in roundi(seconds / 0.1):
		var line := narrator.advance(0.1, false)
		if line != "":
			return line
	return ""


func test_narrator_priority_and_groups() -> void:
	var narrator := Narrator.new()
	narrator.comment("c", "Budi", "semangat")
	narrator.order("a", "Akbar")
	narrator.gift("g", "Sari")
	narrator.alert("Tembok kritis!")
	equal(_next_line(narrator, 1), "Tembok kritis!", "peringatan lebih dulu")
	equal(_next_line(narrator, 1), "Terima kasih, Kak Sari!", "lalu gift")
	equal(_next_line(narrator, 1), "Akbar, satu bakso siap disajikan!", "lalu pesanan")
	equal(_next_line(narrator, 4), "", "jeda kalimat rutin")
	equal(_next_line(narrator, 3), "Budi bilang, semangat", "komentar")
	narrator = Narrator.new()
	for i in 200:
		narrator.order("u%d" % i, "Nama%d" % i)
	equal(_next_line(narrator, 1), "Nama0, Nama1, dan 198 teman lain pesan bakso!", "pesanan digabung")
	equal(narrator.waiting(), 0, "antrean kosong")


func test_narrator_limits() -> void:
	var narrator := Narrator.new()
	for i in 50:
		narrator.comment("u%d" % i, "Nama", "halo")
	check(narrator.waiting() <= Config.NARRATOR_QUEUE, "antrean dibatasi")
	narrator.alert("Penting")
	equal(_next_line(narrator, 1), "Penting", "peringatan tetap masuk saat penuh")
	narrator = Narrator.new()
	narrator.comment("a", "Akbar", "satu")
	_next_line(narrator, 1)
	narrator.comment("a", "Akbar", "dua")
	equal(narrator.waiting(), 0, "satu kalimat per orang dalam 30 detik")
	narrator.gift("g", "Sari")
	narrator.gift("g", "Sari")
	equal(narrator.waiting(), 1, "ucapan gift tidak digandakan")
	narrator = Narrator.new()
	narrator.alert("Basi")
	equal(narrator.advance(Config.NARRATOR_ALERT_AGE + 0.1, false), "", "kalimat basi dibuang")
	narrator.alert("Tunggu")
	equal(narrator.advance(0.1, true), "", "tidak menyela")


func test_narrator_mute_and_forget() -> void:
	var narrator := Narrator.new()
	narrator.order("a", "Akbar")
	narrator.comment("b", "Sari", "halo")
	narrator.forget("a")
	narrator.forget("b")
	equal(_next_line(narrator, 8), "", "penonton terblokir tidak disebut")
	narrator.mute(true)
	narrator.alert("Bahaya")
	narrator.order("a", "Akbar")
	narrator.mute(false)
	equal(_next_line(narrator, 8), "", "tidak ada kalimat tertinggal dari saat bisu")
	narrator.read_comments = false
	narrator.comment("c", "Budi", "halo")
	equal(narrator.waiting(), 0, "komentar dimatikan")


## Kerumunan mendorong prajurit ke depan batas kejar; zombie yang menggigit di sana dulu kebal.
func test_biting_zombie_can_always_be_hit() -> void:
	var sim := GameSim.new()
	sim.waves_enabled = false
	sim.add_test_soldier("a", "Akbar", Vector2(0, Config.CHASE_LIMIT_Y + 0.6))
	var zombie := sim.add_zombie(Vector2(0, Config.CHASE_LIMIT_Y - 0.5))
	run(sim, 1)
	check(zombie.hp < zombie.max_hp, "zombie yang menggigit harus bisa dipukul")
	for case in [[60, 2], [60, 3], [100, 2], [100, 3]]:
		sim = GameSim.new(case[1])
		join(sim, Simulator.new(), case[0])
		var front := 0.0
		while sim.time < 90.0:
			sim.tick()
			for soldier in sim.soldiers:
				front = minf(front, soldier.pos.y)
		check(front >= Config.CHASE_LIMIT_Y, "barisan maju sampai %.1f" % front)
		check(sim.wave_number > 1, "gelombang 1 macet dengan %d penonton" % case[0])


## Lapangan penuh dengan prajurit yang sudah lama bertempur.
func _full_field(sim: GameSim) -> void:
	sim.waves_enabled = false
	for i in Config.MAX_SOLDIERS:
		sim.add_test_soldier("lama%d" % i, "Lama%d" % i, Vector2(-4.5 + i % 10, -1.5 - i / 10 * 0.4)).fighting_since = -100.0 - i


func test_rotation_only_when_full_and_waiting() -> void:
	var sim := GameSim.new()
	_full_field(sim)
	run(sim, 60)
	equal([sim.soldiers.size(), sim.resting.size()], [100, 0], "penuh tetapi tidak ada yang antre")
	sim = GameSim.new()
	sim.waves_enabled = false
	sim.add_test_soldier("a", "Akbar", Vector2(0, -3)).fighting_since = -100.0
	join(sim, Simulator.new(), 10)
	run(sim, 60)
	equal(sim.resting.size(), 0, "masih ada tempat")
	sim = GameSim.new()
	_full_field(sim)
	for soldier in sim.soldiers:
		soldier.fighting_since = 0.0
	join(sim, Simulator.new(), 5)
	run(sim, Config.MIN_DUTY_TIME - 1.0)
	equal(sim.resting.size(), 0, "belum cukup lama bertempur")


func test_rotation_replaces_longest_fighter() -> void:
	var sim := GameSim.new()
	_full_field(sim)
	join(sim, Simulator.new(), 3)
	for i in 400:
		sim.tick()
		check(sim.soldiers.size() <= Config.MAX_SOLDIERS, "batas prajurit")
	var rested := sim.resting.keys()
	rested.sort() # urutan sampai di rumah bergantung jaraknya
	equal(rested, ["lama97", "lama98", "lama99"], "tiga yang paling lama")
	equal(sim.soldiers.size(), 100, "tetap penuh")
	check(sim._user_units.has("sim-user-3"), "pelanggan baru masuk")


func test_attack_command_returns_resting_soldier() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	sim.waves_enabled = false
	var person := source.new_viewer()
	sim._profile(person.user_id, person.name).xp = 30
	equal(sim.submit_event(source.chat(source.new_viewer(), "serang")), "no_soldier", "belum pernah ikut")
	equal(sim.submit_event(source.chat(source.viewer(2), "serang trollnya!")), "ignored", "kalimat biasa jadi komentar")
	equal(sim.fx[-1].type, "comment", "komentar diteruskan")
	sim.resting[person.user_id] = {"name": person.name, "gift_look": true}
	equal(sim.submit_event(source.chat(person, "Serang!")), "accepted", "maju lagi")
	equal(sim.submit_event(source.chat(person, "serang")), "active", "tidak dobel")
	equal(sim.submit_event(source.chat(person)), "active", "tidak bisa sekaligus antre")
	run(sim, 10)
	equal([sim.soldiers.size(), sim.resting.size(), sim.customers.size()], [1, 0, 0], "langsung ke lapangan")
	var soldier := sim.soldiers[0]
	equal([soldier.state, soldier.tier, soldier.hp, soldier.gift_look], [Unit.State.FIGHTING, 2, 140, true], "tingkat dan tampilan tetap")
	equal(sim.submit_event(source.chat(person, "serang")), "active", "sedang bertempur")


func test_attack_while_walking_home() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	_full_field(sim)
	var person := source.new_viewer()
	var soldier := sim.soldiers[0]
	sim._user_units.erase(soldier.user_id)
	soldier.user_id = person.user_id
	sim._user_units[person.user_id] = soldier
	soldier.state = Unit.State.RETIRING
	equal(sim.submit_event(source.chat(person, "serang")), "accepted", "sedang pulang")
	equal(sim.submit_event(source.chat(person, "serang")), "active", "cukup sekali")
	run(sim, 10)
	equal(sim.soldiers.filter(func(unit: Unit) -> bool: return unit.user_id == person.user_id).size(), 1, "satu avatar")


func test_newcomers_and_returning_take_turns() -> void:
	var sim := GameSim.new()
	_full_field(sim)
	join(sim, Simulator.new(), 60)
	for i in 60:
		sim.returning.append({"user_id": "kembali%d" % i, "name": "K", "gift_look": false})
	run(sim, 60)
	var newcomers := 0
	var back := 0
	for soldier in sim.soldiers:
		newcomers += 1 if soldier.user_id.begins_with("sim-user") else 0
		back += 1 if soldier.user_id.begins_with("kembali") else 0
	check(newcomers >= 10 and back >= 10, "baru %d, kembali %d" % [newcomers, back])
	check(absi(newcomers - back) <= 12, "seimbang: baru %d, kembali %d" % [newcomers, back])


func test_resting_after_collapse_and_block() -> void:
	var sim := GameSim.new()
	sim.resting["a"] = {"name": "Akbar", "gift_look": false}
	sim.returning.append({"user_id": "b", "name": "Budi", "gift_look": false})
	sim.block_user("a")
	equal(sim.resting.size(), 0, "yang diblokir hilang dari daftar")
	sim.resting["c"] = {"name": "Citra", "gift_look": false}
	sim._collapse()
	equal([sim.resting.size(), sim.returning.size(), sim.pending.size()], [0, 0, 1], "mulai lagi dari antrean")
	var source := Simulator.new()
	run_until(sim, GameSim.Phase.NORMAL, 200)
	run(sim, 5)
	equal(sim._user_units.has("b"), true, "yang menunggu maju tetap dilayani")


func test_narrator_rest_reminder_is_rare() -> void:
	var narrator := Narrator.new()
	for i in 20:
		narrator.rest("u%d" % i, "Nama")
	equal(narrator.waiting(), 1, "satu pengingat")
	check("serang" in _next_line(narrator, 1), "menyebut perintah serang")


func test_snapshot_restores_progress() -> void:
	var sim := GameSim.new(5)
	var source := Simulator.new()
	join(sim, source, 12)
	sim.submit_event(source.like(source.viewer(1), 1003))
	run(sim, 100)
	sim.submit_event(source.gift(source.viewer(1)))
	sim.block_user("sim-user-2")
	var store := ProgressStore.new("user://uji_simpan.json")
	store.erase()
	store.save_now(sim.snapshot())
	var data := store.load_data(int(Time.get_unix_time_from_system()))
	var again := GameSim.new()
	again.restore(data)
	equal(again.profiles, sim.profiles, "profil sama persis")
	equal([again.wave_number, again.difficulty.percent, again.wall_hp, again.best_wave],
			[sim.wave_number, sim.difficulty.percent, sim.wall_hp, sim.best_wave], "kampung")
	equal(again.like_engine.accepted_likes, 1003, "jumlah like")
	check(again.like_engine.is_balanced(), "neraca like")
	check(again.blocked_users.has("sim-user-2"), "daftar blokir")
	equal([again.soldiers.size(), again.phase], [0, GameSim.Phase.NORMAL], "prajurit memesan lagi")
	run(again, Config.RESUME_DELAY - 1.0)
	equal(again.phase, GameSim.Phase.NORMAL, "penonton sempat memesan sebelum gelombang")
	run(again, 2)
	equal(again.phase, GameSim.Phase.UNDER_ATTACK, "gelombang berlanjut")
	store.erase()


func test_snapshot_after_collapse_starts_over() -> void:
	var sim := GameSim.new()
	sim.wave_number = 6
	sim.break_wall()
	sim.tick()
	var village: Dictionary = sim.snapshot().village
	equal([village.wave_number, village.wall_hp, village.difficulty, village.rebirths], [1, Config.WALL_HP, 100, 1], "level 1")


func test_store_survives_damage() -> void:
	var path := "user://uji_rusak.json"
	var store := ProgressStore.new(path)
	store.erase()
	equal(store.load_data(0), {}, "belum ada berkas")
	var sim := GameSim.new()
	sim._profile("a", "Akbar").xp = 30
	store.save_now(sim.snapshot())
	sim.profiles["a"].xp = 80
	store.save_now(sim.snapshot())
	# Terpotong di tengah: versi sebelumnya dipakai.
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{\"version\":1,\"prof")
	file.close()
	equal(store.load_data(0).profiles["a"].xp, 30, "memakai cadangan")
	# Menyimpan lagi tidak boleh menimpa cadangan yang baik dengan berkas rusak.
	check(FileAccess.file_exists(path + ".rusak") and not FileAccess.file_exists(path), "berkas rusak langsung disisihkan")
	store.save_now(sim.snapshot())
	equal(store._read(path + ".bak").profiles["a"].xp, 30, "cadangan masih utuh setelah menyimpan")
	equal(store.load_data(0).profiles["a"].xp, 80, "berkas baru terbaca")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("rusak lagi")
	file.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".bak"))
	equal(store.load_data(0), {}, "tanpa cadangan mulai kosong")
	check(FileAccess.file_exists(path + ".rusak"), "berkas rusak disisihkan")
	# Nilai yang disunting tidak merusak permainan.
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "blocked": [], "profiles": {"a": {"name": "A", "xp": "banyak"}, "b": 3},
			"village": {"wave_number": -4, "difficulty": 99999, "wall_hp": 0, "reserve": 5000000}}))
	file.close()
	sim = GameSim.new()
	sim.restore(store.load_data(0))
	equal([sim.profiles.size(), sim.profiles["a"].xp, sim.wave_number, sim.difficulty.percent, sim.wall_hp, sim.like_engine.reserve],
			[1, 0, 1, Config.DIFFICULTY_MAX_PERCENT, 1, 0], "nilai aneh dibatasi")
	store.erase()


func test_store_drops_old_profiles() -> void:
	var store := ProgressStore.new("user://uji_lama.json")
	store.erase()
	var sim := GameSim.new()
	sim._profile("lama", "Lama").seen = 0
	sim._profile("baru", "Baru").seen = 91 * ProgressStore.DAY
	store.save_now(sim.snapshot())
	equal(store.load_data(91 * ProgressStore.DAY).profiles.keys(), ["baru"], "penonton yang lama tidak datang dihapus")
	store.erase()


func _sample(quality: Quality, fps: float, seconds: float) -> int:
	var changes := 0
	for i in roundi(fps * seconds):
		changes += 1 if quality.sample(1.0 / fps) else 0
	return changes


func test_quality_follows_fps() -> void:
	var quality := Quality.new()
	equal(_sample(quality, 60, 60), 0, "lancar tetap tinggi")
	_sample(quality, 25, 3.9)
	equal(quality.level, Quality.Level.MEDIUM, "turun satu tingkat")
	_sample(quality, 25, 10)
	equal(quality.level, Quality.Level.LOW, "turun sampai rendah")
	_sample(quality, 47, 100)
	equal(quality.level, Quality.Level.LOW, "tidak naik saat pas-pasan")
	_sample(quality, 60, 23)
	equal(quality.level, Quality.Level.MEDIUM, "naik setelah longgar")
	# Mesin yang selalu berat di tingkat lebih tinggi: percobaan naik makin jarang.
	var changes := 0
	for i in 600:
		changes += _sample(quality, 60.0 if quality.level == Quality.Level.LOW else 25.0, 1.0)
	check(changes < 16, "bolak-balik %d kali dalam 10 menit" % changes)
	quality.automatic = false
	equal(_sample(quality, 10, 10), 0, "pilihan host tidak diubah")


## Menjalankan konfirmasi dengan batas 9 nama per halaman; hasilnya user_id → detik saat pertama tampil.
func _show_orders(confirm: OrderConfirm, seconds: float) -> Dictionary:
	var shown := {}
	for i in roundi(seconds * 60.0):
		confirm.advance(1.0 / 60.0, func(entries: Array) -> bool: return entries.size() <= 9)
		for entry in confirm.page:
			if not shown.has(entry.user_id):
				shown[entry.user_id] = i / 60.0
	return shown


func test_every_order_is_confirmed_by_name() -> void:
	var confirm := OrderConfirm.new()
	for i in 20:
		confirm.add("u%d" % i, "Budi")
	var shown := _show_orders(confirm, 6.5)
	equal(shown.size(), 20, "semua tampil, termasuk nama yang sama")
	check(shown.values().max() < 3.0, "paling lama %.2f detik" % shown.values().max())
	equal(confirm.total_skipped, 0, "tidak ada yang terlewat")
	check(not confirm.is_showing(), "hilang setelah selesai")
	# Terlalu banyak sekaligus: jumlah yang tidak sempat tampil harus jujur.
	for i in 100:
		confirm.add("v%d" % i, "Sari")
	shown = _show_orders(confirm, 6.0)
	equal(shown.size() + confirm.total_skipped, 100, "tampil ditambah terlewat")
	check(shown.size() >= 27 and shown.values().max() < 3.0, "%d nama tampil" % shown.size())


func test_queue_numbers_follow_the_line() -> void:
	var sim := GameSim.new()
	var source := Simulator.new()
	for i in 8:
		sim.submit_event(source.chat(source.new_viewer()))
	equal(sim.queue_numbers()["sim-user-7"], 7, "urutan masuk")
	run(sim, 8)
	var numbers := sim.queue_numbers()
	check(not numbers.has("sim-user-1"), "yang sudah dilayani tidak bernomor")
	equal(numbers.get("sim-user-8", 0), numbers.size(), "yang terakhir di ujung")
	sim.returning.append({"user_id": "x", "name": "X", "gift_look": false})
	equal(sim.queue_numbers(), {}, "tanpa nomor saat dua jalur bergantian")


func test_troll_always_gets_to_slam() -> void:
	for count: int in [10, 50, 100]:
		for random_seed in 4:
			var sim := GameSim.new(random_seed + 1)
			sim.waves_enabled = false
			for i in count:
				@warning_ignore("integer_division")
				sim.add_test_soldier("u%d" % i, "U", Vector2(-4.5 + i % 10, -4.0 - (i / 10) * 0.25))
			sim.add_troll()
			var slams := 0
			var hurt := false
			for i in 900:
				sim.tick()
				slams += sim.fx.filter(func(item: Dictionary) -> bool: return item.type == "slam").size()
				hurt = hurt or sim.soldiers.any(func(unit: Unit) -> bool: return unit.hp < unit.max_hp)
				sim.fx.clear()
				if sim.zombies.is_empty():
					break
			check(slams > 0 and hurt, "%d prajurit: %d pukulan" % [count, slams])
			if count > 10:
				check(sim.zombies.is_empty(), "troll tetap bisa dikalahkan %d prajurit" % count)


# --- Serangan dari tap dan gift (GDD §4A) -----------------------------------

func _tap_sim(players: int, waves := false) -> GameSim:
	var sim := GameSim.new(3)
	sim.tap_combat = true
	sim.gift_combat = true
	sim.waves_enabled = waves
	var source := Simulator.new()
	join(sim, source, players)
	run(sim, 20)
	_tap_source = source
	return sim


var _tap_source: Simulator


func _unit(sim: GameSim, number: int) -> Unit:
	return sim._user_units.get("sim-user-%d" % number) as Unit


func _tap(sim: GameSim, number: int, count := 1) -> String:
	return sim.submit_event(_tap_source.like(_tap_source.viewer(number), count))


func _give(sim: GameSim, number: int, gift: String, combo := "") -> String:
	return sim.submit_event(_tap_source.gift(_tap_source.viewer(number), gift, combo))


func test_only_the_tapper_attacks() -> void:
	for active: int in [1, 2]:
		var sim := _tap_sim(2)
		equal([_unit(sim, 1).state, _unit(sim, 2).state], [Unit.State.IN_BASE, Unit.State.IN_BASE], "keduanya menunggu di markas")
		var id := _unit(sim, active).id
		_tap(sim, active, 50) # satu kiriman berisi banyak tap tetap satu jendela
		sim.tick()
		equal(_unit(sim, active).state, Unit.State.DEPLOYING, "maju")
		run(sim, 7.8)
		equal(_unit(sim, active).state, Unit.State.FIGHTING, "masih menyerang sebelum 8 detik")
		equal(_unit(sim, 3 - active).state, Unit.State.IN_BASE, "yang lain tetap di markas")
		run(sim, 0.3)
		equal(_unit(sim, active).state, Unit.State.RETIRING, "pulang setelah 8 detik")
		run(sim, 5)
		equal([_unit(sim, active).state, _unit(sim, active).id], [Unit.State.IN_BASE, id], "avatar yang sama di markas")


func test_tap_refreshes_window() -> void:
	var sim := _tap_sim(1)
	_tap(sim, 1)
	run(sim, 6)
	var event := _tap_source.like(_tap_source.viewer(1), 1)
	equal(sim.submit_event(event), "accepted", "tap kedua")
	equal(_unit(sim, 1).tap_left, Config.TAP_TICKS, "kembali ke 8 detik, tidak menumpuk")
	run(sim, 4)
	equal(sim.submit_event(event), "duplicate", "event kembar")
	check(_unit(sim, 1).tap_left <= 40, "event kembar tidak menyegarkan")
	equal(sim.like_engine.accepted_likes, 2, "event kembar tidak menambah like kakek")


func test_attack_command_turns_soldier_around() -> void:
	var sim := _tap_sim(1)
	var unit := _unit(sim, 1)
	unit.hp = 37
	equal(sim.submit_event(_tap_source.chat(_tap_source.viewer(1), "serang")), "accepted", "serang dari markas")
	run(sim, 8.3)
	equal(unit.state, Unit.State.RETIRING, "sedang pulang")
	_tap(sim, 1)
	check(unit.state in [Unit.State.FIGHTING, Unit.State.DEPLOYING], "berbalik")
	run(sim, 14)
	equal([unit.state, unit.hp, sim._user_units.size()], [Unit.State.IN_BASE, 37, 1], "HP tidak pulih dan avatar tidak ganda")
	equal(sim.submit_event(_tap_source.chat(_tap_source.viewer(9), "serang")), "no_soldier", "belum punya prajurit")
	equal(sim.submit_event(_tap_source.chat(_tap_source.viewer(1))), "active", "tidak bisa pesan avatar kedua")


func test_gift_window_is_separate_from_tap() -> void:
	for case: Array in [["mawar", 100, 0], ["donat", 200, 1], ["galaksi", 300, 1]]:
		var sim := _tap_sim(1)
		var unit := _unit(sim, 1)
		_give(sim, 1, case[0])
		equal([unit.gift_left, unit.tap_left, unit.ulti_pending], [case[1], 0, case[2]], "gift %s" % case[0])
		run(sim, case[1] / 10.0 - 0.1)
		equal(unit.state, Unit.State.FIGHTING, "%s: bertahan sampai habis" % case[0])
		run(sim, 0.4)
		equal(unit.state, Unit.State.RETIRING, "%s: lalu pulang" % case[0])
	var again := _tap_sim(1)
	_give(again, 1, "galaksi")
	run(again, 5)
	_give(again, 1, "mawar")
	check(_unit(again, 1).gift_left > 240, "gift kecil tidak memotong sisa gift besar")
	equal(_give(again, 1, "donat", "c1"), "accepted", "combo pertama")
	equal(_give(again, 1, "donat", "c1"), "duplicate", "combo yang sama")
	equal(_unit(again, 1).ulti_pending, 2, "satu ulti per combo")
	_give(again, 1, "tidak dikenal")
	equal(_unit(again, 1).ulti_pending, 2, "gift tak terdaftar hanya visual")


func test_gift_visual_only_gives_no_power() -> void:
	var sim := _tap_sim(1)
	sim.gift_combat = false
	_give(sim, 1, "galaksi")
	equal([_unit(sim, 1).attack_ticks(), _unit(sim, 1).ulti_pending], [0, 0], "GIFT_VISUAL_ONLY")
	sim.gift_enabled = false
	equal(_give(sim, 1, "galaksi"), "ignored", "GIFT_OFF")


func test_broth_blast_shares_one_budget() -> void:
	var sim := _tap_sim(1)
	_give(sim, 1, "galaksi")
	_give(sim, 1, "donat")
	run(sim, 4)
	for i in 4:
		sim.add_zombie(Vector2(_unit(sim, 1).pos.x + i * 0.1, _unit(sim, 1).pos.y - 1.0 - i * 0.4))
	var troll := sim.add_troll()
	troll.pos = Vector2(0.0, -6.0)
	sim.fx.clear()
	var hits := {}
	var fired: Array[float] = []
	for i in 130:
		sim.tick()
		for item in sim.fx:
			if item.type == "ulti":
				fired.append(sim.time)
				hits[fired.size()] = 0
			elif item.type == "ulti_hit":
				hits[fired.size()] += item.amount
		sim.fx.clear()
	equal(fired.size(), 2, "dua gift, dua ulti")
	check(fired[1] - fired[0] >= Config.ULTI_COOLDOWN_TICKS * Config.TICK - 0.01, "ada jeda")
	for total: int in hits.values():
		check(total > 0 and total <= Config.ULTI_DAMAGE, "damage %d dalam anggaran" % total)
	equal(sim.contribution["sim-user-1"].ulti, hits.values().reduce(func(a: int, b: int) -> int: return a + b), "tercatat")


func test_broth_blast_respects_wave_budget() -> void:
	var sim := _tap_sim(1)
	_give(sim, 1, "galaksi")
	sim.start_wave_now()
	equal(sim.ulti_left, 250, "25% dari 1000 HP")
	var total := 0
	for i in 600:
		if i % 20 == 0:
			_give(sim, 1, "galaksi")
		sim.tick()
		for item in sim.fx:
			total += item.amount if item.type == "ulti_hit" and sim.wave_number == 1 else 0
		sim.fx.clear()
	check(total > 0 and total <= 250, "damage ulti gelombang ini %d" % total)


func test_field_capacity_with_taps() -> void:
	var sim := _tap_sim(1)
	for i in Config.MAX_SOLDIERS + 5:
		var unit := sim.add_test_soldier("isi-%d" % i, "Isi", Vector2(0, -3))
		unit.state = Unit.State.RETIRING
		sim._enter_base(unit)
		sim.submit_event({"id": "isi-%d" % i, "type": "like", "user_id": "isi-%d" % i, "count": 1})
	_tap(sim, 1)
	var most := 0
	for i in 300:
		for k in Config.MAX_SOLDIERS + 5:
			if i % 50 == 0:
				sim.submit_event({"id": "tap-%d-%d" % [i, k], "type": "like", "user_id": "isi-%d" % k, "count": 1})
		sim.tick()
		most = maxi(most, Config.MAX_SOLDIERS - sim._field_room())
	equal(most, Config.MAX_SOLDIERS, "lapangan tidak melebihi batas")
	equal(_unit(sim, 1).state, Unit.State.IN_BASE, "menunggu giliran")
	equal(_unit(sim, 1).tap_left, Config.TAP_TICKS, "waktu tidak hangus saat menunggu")
	run(sim, 40)
	check(_unit(sim, 1).state != Unit.State.IN_BASE or _unit(sim, 1).tap_left == 0, "akhirnya mendapat giliran")
	equal(sim._user_units.size(), sim.soldiers.size() + sim.base.size(), "tidak ada avatar ganda")


func test_long_duty_rotates_with_taps() -> void:
	var sim := _tap_sim(1)
	for i in Config.MAX_SOLDIERS:
		sim.add_test_soldier("isi-%d" % i, "Isi", Vector2(0, -3)).gift_left = 5000
	_tap(sim, 1)
	run(sim, Config.MIN_DUTY_TIME + 15.0)
	equal(_unit(sim, 1).fighting_since > 0.0 or _unit(sim, 1).tap_left == 0, true, "yang menunggu maju")
	equal(sim._user_units.size(), Config.MAX_SOLDIERS + 1, "yang digantikan tidak hilang")


func test_collapse_and_death_clear_powers() -> void:
	var sim := _tap_sim(3)
	_give(sim, 1, "galaksi")
	run(sim, 4)
	_unit(sim, 1).hp = 0
	sim.tick()
	equal(_unit(sim, 1), null, "gugur menghapus avatar dan kekuatannya")
	_tap(sim, 2)
	sim.break_wall()
	run(sim, 1)
	equal([sim.base.size(), sim.soldiers.size(), sim._user_units.size(), sim.ulti_left], [0, 0, 0, 0], "runtuh membersihkan semua")
	_tap(sim, 2)
	run_until(sim, GameSim.Phase.NORMAL, 150)
	run(sim, 20)
	check(_unit(sim, 2) == null or _unit(sim, 2).attack_ticks() == 0, "tidak ada sisa jendela serang")


func test_blocked_viewer_leaves_base() -> void:
	var sim := _tap_sim(2)
	sim.block_user("sim-user-1")
	equal([_unit(sim, 1), sim.base.size()], [null, 1], "hilang dari markas")
	equal(_tap(sim, 1), "blocked", "tidak bisa maju lagi")


## Kerumunan yang saling dorong tidak boleh melompat atau bergetar.
func test_crowd_moves_smoothly() -> void:
	var sim := GameSim.new(1)
	var source := Simulator.new()
	join(sim, source, 60)
	var last := {}
	var steps := 0
	var reversed := 0
	var farthest := 0.0
	for i in 1200:
		sim.tick()
		sim.fx.clear()
		for unit in sim.soldiers:
			var step := unit.pos - unit.prev_pos
			var before: Vector2 = last.get(unit.id, Vector2.ZERO)
			last[unit.id] = step
			if unit.state != Unit.State.FIGHTING:
				continue
			steps += 1
			farthest = maxf(farthest, step.length())
			if minf(step.length(), before.length()) > 0.02 and step.normalized().dot(before.normalized()) < -0.3:
				reversed += 1
	check(farthest <= 0.55, "langkah terjauh %.2f" % farthest)
	check(reversed * 100 <= steps * 4, "%d dari %d langkah berbalik arah" % [reversed, steps])


## Kakek tidak boleh menghabiskan jatahnya di awal lalu diam selama sisa gelombang.
func test_grandpas_keep_throwing() -> void:
	var sim := _tap_sim(20)
	sim.wave_number = 2
	sim.submit_event(_tap_source.like(_tap_source.viewer(1), 5000))
	sim.start_wave_now()
	var idle := 0
	var longest := 0
	while sim.phase == GameSim.Phase.UNDER_ATTACK:
		if sim.tick_count % 30 == 0:
			for number in range(1, 21):
				_tap(sim, number)
		sim.tick()
		idle = idle + 1 if sim._front_zombie() != null else idle
		for item in sim.fx:
			if item.type == "throw":
				longest = maxi(longest, idle)
				idle = 0
		sim.fx.clear()
	longest = maxi(longest, idle)
	check(longest <= 60, "diam terlama %.1f detik" % (longest / 10.0))


## Rombongan yang pulang bersamaan tidak boleh berdiri di titik yang sama.
func test_base_has_room() -> void:
	var sim := _tap_sim(30)
	run(sim, 40)
	var shown := sim.visible_base()
	equal([sim.base.size(), shown.size()], [30, Config.MAX_BASE_VISIBLE], "sebagian terlihat")
	for i in shown.size():
		for k in i:
			check(shown[i].pos.distance_to(shown[k].pos) > 0.9, "jarak di markas")
