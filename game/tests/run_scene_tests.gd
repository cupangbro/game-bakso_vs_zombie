extends SceneTree
## Uji scene lengkap lewat tombol simulator, tanpa jendela:
## godot --headless --path game --script res://tests/run_scene_tests.gd

const FishTts := preload("res://view/fish_tts.gd")
const Main := preload("res://view/main.gd")
const ProgressStore := preload("res://core/progress_store.gd")

var _failures := 0


func _initialize() -> void:
	await process_frame
	await _test_reset_stops_scenario("perisai", 3.0)
	await _test_reset_stops_scenario("gift", 3.0)
	await _test_reset_stops_scenario("30v30", 1.0)
	await _test_reset_stops_scenario("demo", 3.0)
	await _test_reset_stops_scenario("likes100k", 3.0)
	await _test_reset_stops_scenario("10k", 3.0)
	await _test_host_panel()
	await _test_voice_fallback()
	await _test_progress_survives_restart()
	await _test_tap_buttons()
	print("%d gagal" % _failures)
	quit(1 if _failures > 0 else 0)


## Menekan "Sesi baru" di tengah skenario harus menghasilkan sesi kosong yang tetap kosong.
func _test_reset_stops_scenario(scenario: String, seconds_before: float) -> void:
	var main := Main.new()
	main._args = {"scenario": scenario}
	root.add_child(main)
	_advance(main, seconds_before)
	var used: bool = not main.sim._seen_events.is_empty() or not main.sim.soldiers.is_empty()
	_press(main, "Sesi baru")
	_advance(main, 25.0)
	var sim := main.sim
	var clean: bool = sim._seen_events.is_empty() and sim.like_engine.accepted_likes == 0 \
			and sim.like_engine.reserve == 0 and main.source.viewer_count() == 0 \
			and sim.soldiers.is_empty() and sim.customers.is_empty() and sim.pending.is_empty() and sim.waves_enabled
	if not used or not clean:
		_failures += 1
	print("%s reset skenario %s" % ["LULUS" if used and clean else "GAGAL", scenario])
	main.queue_free()
	await process_frame


## Menekan tombol asli di panel host.
func _test_host_panel() -> void:
	var main := Main.new()
	main._args = {"scenario": "demo"}
	root.add_child(main)
	main.host.show()
	_advance(main, 3.0)
	_check(not main._recent.is_empty(), "penonton terakhir tercatat")
	var target: String = main._recent[0].user_id
	var target_name: String = main._recent[0].name
	_press_host(main, "Blokir %s" % target_name)
	_check(main.sim.blocked_users.has(target), "blokir")
	_check(main._recent.any(func(person: Dictionary) -> bool: return person.blocked), "tetap di daftar")

	_press_host(main, "Narator: bicara")
	_check(main.narrator.muted, "bisu")
	_advance(main, 1.0)
	_press_host(main, "Narator: BISU")
	_check(not main.narrator.muted, "bicara lagi")
	_press_host(main, "Efek gift: visual saja")
	_check(not main.sim.gift_enabled, "gift mati")

	_press_host(main, "Jeda permainan")
	var ticks: int = main.sim.tick_count
	_advance(main, 2.0)
	_check(main.sim.tick_count == ticks, "jeda menghentikan waktu")
	_press_host(main, "Lanjutkan permainan")
	_press_host(main, "STOP DARURAT")
	ticks = main.sim.tick_count
	var likes: int = main.sim.like_engine.accepted_likes
	main.sim.submit_event(main.source.like(main.source.viewer(3), 50))
	_advance(main, 2.0)
	_check(main.sim.tick_count == ticks and main.sim.like_engine.accepted_likes == likes, "stop menolak event")
	_check(main.hud.curtain and main.narrator.waiting() == 0, "tirai dan narator kosong")
	_press_host(main, "LANJUTKAN SIARAN")
	_advance(main, 1.0)
	_check(main.sim.tick_count > ticks and main.sim.accepting, "siaran lanjut")

	_press_host(main, "Sesi baru")
	_check(main.sim.tick_count > ticks, "sesi baru perlu ditekan dua kali")
	_advance(main, 0.1)
	_press_host(main, "Tekan lagi: kampung mulai dari awal")
	_check(main.sim.tick_count == 0, "sesi baru")
	_check(not main.sim.gift_enabled and main.sim.blocked_users.has(target), "pilihan aman host bertahan")
	main.queue_free()
	await process_frame


## Layanan suara yang tidak terjangkau tidak boleh menghentikan narator.
func _test_voice_fallback() -> void:
	var id := "0123456789abcdef0123456789abcdef"
	_check(FishTts.parse_voice_id("https://fish.audio/m/%s/" % id) == id, "tautan suara dibaca")
	_check(FishTts.parse_voice_id("bukan id") == "", "ID suara salah ditolak")
	var main := Main.new()
	root.add_child(main)
	_check(not main.voice.fish.usable(), "tanpa kunci memakai suara sistem")
	main.voice.fish.api_key = "kunci-uji"
	main.voice.fish.voice_id = id
	main.voice.fish.url = "http://127.0.0.1:1/"
	for attempt in FishTts.MAX_FAILURES:
		_check(main.voice.fish.usable(), "percobaan %d" % (attempt + 1))
		main.voice.say("Halo")
		for i in 100:
			if not main.voice.fish.waiting():
				break
			await create_timer(0.05).timeout
		_check(main.voice.speaking() and not main.voice._on_fish, "pindah ke suara cadangan")
	_check(not main.voice.fish.usable() and "Fish Audio" in main.voice.status(), "berhenti mencoba dan memberi tahu host")
	main.queue_free()
	await process_frame


## Menutup dan membuka lagi memulihkan tingkat dan kampung; "Hapus semua progres" menghapusnya.
func _test_progress_survives_restart() -> void:
	var path := "user://uji_progres.json"
	ProgressStore.new(path).erase()
	var main := Main.new()
	root.add_child(main)
	main._use_store(ProgressStore.new(path))
	main.sim._profile("a", "Akbar").xp = 80
	main.sim.wave_number = 3
	main.queue_free()
	await process_frame
	main = Main.new()
	root.add_child(main)
	main._use_store(ProgressStore.new(path))
	_check(main.sim.tier_of("a") == 3 and main.sim.wave_number == 3, "dipulihkan setelah dibuka lagi")
	main.host.show()
	_press_host(main, "Sesi baru")
	_press_host(main, "Tekan lagi: kampung mulai dari awal")
	_check(main.sim.tier_of("a") == 3 and main.sim.wave_number == 1, "sesi baru menyimpan tingkat")
	_press_host(main, "Hapus semua progres")
	_check(main.sim.tier_of("a") == 3, "hapus progres perlu ditekan dua kali")
	_press_host(main, "Tekan lagi: hapus SEMUA tingkat dan rekor")
	_check(main.sim.tier_of("a") == 1 and not FileAccess.file_exists(path), "progres terhapus")
	main.queue_free()
	await process_frame
	ProgressStore.new(path).erase()


## Tombol dua pemain, gift, dan pilihan host pada aturan tap.
func _test_tap_buttons() -> void:
	var main := Main.new()
	main._args = {"scenario": "serang"}
	root.add_child(main)
	for i in 200:
		main._process(0.1)
	_check(main.sim.base.size() == 2, "Akbar dan Sari menunggu di markas")
	main._on_action("tapA")
	main._process(0.1)
	_check(main.sim.soldiers.size() == 1 and main.sim.soldiers[0].display_name == "Akbar", "hanya Akbar maju")
	main._on_action("giftB_donat")
	_check(main.sim._user_units["sim-user-2"].gift_left == 200, "Donat Sari 20 detik")
	var left: int = main.sim._user_units["sim-user-1"].tap_left
	main._on_host_action("pause")
	for i in 30:
		main._process(0.1)
	_check(main.sim._user_units["sim-user-1"].tap_left == left, "jeda host membekukan timer")
	main._on_host_action("pause")
	main._on_action("taps")
	for i in 150:
		main._process(0.1)
	_check(main.sim.soldiers.size() == 2 and main.sim.base.is_empty(), "tap otomatis menahan semua prajurit di lapangan")
	main._on_action("taps")
	for i in 330:
		main._process(0.1)
	_check(main.sim.soldiers.is_empty(), "tap otomatis berhenti dan semua pulang")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(500, 700)
	root.push_input(click)
	main._process(0.1)
	_check(main.sim.base.all(func(unit: RefCounted) -> bool: return unit.attack_ticks() > 0), "klik layar dihitung tap semua penonton")
	_check(not main.sim.soldiers.is_empty(), "prajurit maju setelah klik")
	main._on_action("reset")
	_check(main.sim.base.is_empty() and main.sim.soldiers.is_empty() and main.sim.tap_combat, "sesi baru kosong")
	main._on_host_action("gift")
	_check(not main.sim.gift_combat and main.sim.gift_enabled, "host mematikan uji tempur")
	await _test_gift_mode_stops_powers()
	main.queue_free()
	await process_frame
	main = Main.new()
	root.add_child(main)
	_check(main.sim.tap_combat and not main.sim.gift_combat, "default tetap GIFT_VISUAL_ONLY")
	main.queue_free()
	await process_frame


## Panel host pindah dari UJI TEMPUR: Donat yang masih menunggu tidak boleh menembakkan ulti.
func _test_gift_mode_stops_powers() -> void:
	for presses: int in [1, 2]: # visual saja, lalu mati
		for charging: bool in [false, true]:
			var main := Main.new()
			main._args = {"scenario": "serang"}
			root.add_child(main)
			main.sim.waves_enabled = false
			for i in 200:
				main._process(0.1)
			main._on_action("giftA_donat")
			var akbar: RefCounted = main.sim._user_units["sim-user-1"]
			if charging:
				for i in 30:
					main._process(0.1)
				main.sim.add_troll().pos = Vector2(0, -6)
				for i in 100:
					if akbar.ulti_timer > 0:
						break
					main._process(0.1)
				_check(akbar.ulti_timer > 0, "ulti sedang diisi")
			main._on_action("tapB")
			for i in presses:
				main._on_host_action("gift")
			var sari: RefCounted = main.sim._user_units["sim-user-2"]
			_check(akbar.gift_left == 0 and akbar.ulti_pending == 0 and akbar.ulti_timer == 0, "efek gift berhenti")
			_check(sari.tap_left == 80, "waktu tap tetap")
			_check(main.sim.gift_enabled == (presses == 1), "mode sesuai panel")
			if not charging:
				main._on_action("troll")
			for i in 300:
				main._process(0.1)
			_check(main.sim.contribution.get("sim-user-1", {"ulti": 0}).ulti == 0, "tidak ada Semburan Kuah")
			main.queue_free()
			await process_frame


func _check(passed: bool, label: String) -> void:
	if not passed:
		_failures += 1
	print("%s host dan suara: %s" % ["LULUS" if passed else "GAGAL", label])


func _press_host(main: Main, label: String) -> void:
	main._process(0.0)
	for button: Button in main.host.find_children("*", "Button", true, false):
		if button.text == label and not button.is_queued_for_deletion():
			button.pressed.emit()
			return
	_failures += 1
	printerr("tombol host %s tidak ada" % label)


func _advance(main: Main, seconds: float) -> void:
	for i in roundi(seconds / 0.1):
		main._process(0.1)


func _press(main: Main, label: String) -> void:
	for button: Button in main.panel.find_children("*", "Button", true, false):
		if button.text == label:
			button.pressed.emit()
			return
	_failures += 1
	printerr("tombol %s tidak ada" % label)
