extends SceneTree
## Uji aturan P0 tanpa tampilan:
## godot --headless --path game --script res://tests/run_tests.gd

const Config := preload("res://core/config.gd")
const GameSim := preload("res://core/game_sim.gd")
const LikeEngine := preload("res://core/like_engine.gd")
const NameFilter := preload("res://core/name_filter.gd")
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
