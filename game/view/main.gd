extends Node
## Menghubungkan simulator, GameSim, dan tampilan.
## Argumen setelah `--`: --scenario=serang|semburan|30v30|likes100k|gift|troll|batas|perisai|tingkat|10k|demo|runtuh, --seconds=N, --shot=path.png, --shot-at=N, --panel, --host, --simpan, --otomatis, --kualitas=0|1|2

const Config := preload("res://core/config.gd")
const GameSim := preload("res://core/game_sim.gd")
const HostPanel := preload("res://view/host_panel.gd")
const Hud := preload("res://view/hud.gd")
const Narrator := preload("res://core/narrator.gd")
const ProgressStore := preload("res://core/progress_store.gd")
const Quality := preload("res://view/quality.gd")
const Sfx := preload("res://view/sfx.gd")
const Simulator := preload("res://adapters/simulator.gd")
const SimulatorPanel := preload("res://view/simulator_panel.gd")
const Voice := preload("res://view/voice.gd")
const WorldView := preload("res://view/world_view.gd")

const SAVE_PATH := "user://progres.json"
const SAVE_INTERVAL := 10.0
## Skenario yang mengatur prajurit sendiri memakai aturan lama: bertempur tanpa menunggu tap.
const AUTO_FIGHT: Array[String] = ["30v30", "likes100k", "gift", "troll", "batas", "perisai", "tingkat"]
const TAP_EVERY_TICKS := 30 # tap otomatis: tiap penonton 3 detik sekali
const CROWD_VIEWERS := 10000
const CROWD_EVENTS_PER_TICK := 100 # 1.000 event per detik

var sim: GameSim
var source: Simulator
var world: WorldView
var hud: Hud
var sfx: Sfx
var panel: SimulatorPanel
var host: HostPanel
var narrator := Narrator.new()
var voice: Voice

var quality := Quality.new()
var store: ProgressStore # null: progres sesi ini tidak disimpan

var _save_timer := 0.0
var _accumulator := 0.0
var _speed := 1
var _paused := false
var _stopped := false
var _recent: Array[Dictionary] = []
var _auto := false
var _crowd := false
var _tapping := false
var _auto_timer := 0.0
var _args := {}
var _elapsed := 0.0
var _frame_times: Array[float] = []
var _shot_taken := false
var _script_done := false
var _shield_script: Array[Dictionary] = []


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=")
		_args[pair[0]] = pair[1] if pair.size() > 1 else ""
	_fit_window()
	sfx = Sfx.new()
	add_child(sfx)
	voice = Voice.new()
	voice.narrator = narrator
	add_child(voice)
	if DisplayServer.get_name() != "headless":
		voice.fish.load_settings()
	_new_session()
	# Skenario uji selalu mulai kosong dan tidak menyentuh progres asli, kecuali diminta.
	if (not _args.has("scenario") and DisplayServer.get_name() != "headless") or _args.has("simpan"):
		_use_store(ProgressStore.new(SAVE_PATH))
	if _args.has("kualitas"):
		quality.automatic = false
		quality.level = clampi(int(_args.kualitas), 0, 2) as Quality.Level
		world.set_quality(quality.level)
	elif _args.has("seconds"):
		quality.automatic = false # pengukuran tidak boleh berubah di tengah jalan
	panel = SimulatorPanel.new()
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	layer.add_child(panel)
	panel.action.connect(_on_action)
	panel.visible = not _args.has("scenario") or _args.has("panel")
	host = HostPanel.new()
	host.visible = false
	add_child(host)
	host.action.connect(_on_host_action)
	host.block_requested.connect(_on_block)
	host.voice_settings.connect(func(key: String, voice_id: String) -> void:
		voice.stop()
		voice.fish.save_settings(key, voice_id))
	host.voice_test.connect(func() -> void:
		voice.stop()
		voice.say("Halo semuanya! Bakso Pak Bakso sudah siap, ayo pesan!"))
	host.show_voice_settings(voice.fish.voice_id, not voice.fish.api_key.is_empty())
	# Saat mengukur atau memotret, jendela kedua tidak dibuka.
	if DisplayServer.get_name() != "headless" and (not _args.has("seconds") or _args.has("host")):
		_show_host()
	_start_scenario()


func _use_store(new_store: ProgressStore) -> void:
	store = new_store
	var data := store.load_data(int(Time.get_unix_time_from_system()))
	if not data.is_empty():
		sim.restore(data)


func _exit_tree() -> void:
	if store != null:
		store.save_now(sim.snapshot())
	sim.dispose()


func _show_host() -> void:
	var window := get_window()
	host.position = window.position + Vector2i(window.size.x + 24, 0)
	host.show()


## Memaksa jendela tegak 9:16 yang muat di layar. Dilewati saat mengukur (--seconds), karena
## Godot tidak meneruskan --resolution ke skrip dan ukurannya akan tertimpa.
func _fit_window() -> void:
	if DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor() \
			or _args.has("seconds"):
		return
	var window := get_window()
	var area := DisplayServer.screen_get_usable_rect(window.current_screen)
	var height := int(area.size.y * 0.88)
	window.mode = Window.MODE_WINDOWED
	window.size = Vector2i(roundi(height * 9.0 / 16.0), height)
	window.position = area.position + (area.size - window.size) / 2


func _new_session() -> void:
	for node in [world, hud]:
		if node != null:
			(node as Node).queue_free()
	if sim != null:
		sim.dispose()
	sim = GameSim.new(randi())
	sim.tap_combat = not _args.has("otomatis") and _args.get("scenario", "") not in AUTO_FIGHT
	source = Simulator.new()
	world = WorldView.new()
	add_child(world)
	world.setup(sim)
	world.set_quality(quality.level)
	hud = Hud.new()
	add_child(hud)
	hud.setup(sim, world)
	_accumulator = 0.0
	_recent.clear()
	narrator.clear()
	voice.stop()


func _start_scenario() -> void:
	match _args.get("scenario", ""):
		"serang":
			# Dua pemain, Akbar dan Sari. Tap dan gift dari panel simulator.
			sim.gift_combat = true
			for i in 2:
				sim.submit_event(source.chat(source.new_viewer()))
		"semburan":
			# Peragaan: delapan pemain, tap, lalu Donat di depan troll.
			sim.gift_combat = true
			sim.wave_number = 3
			for i in 8:
				sim.submit_event(source.chat(source.new_viewer()))
		"30v30":
			sim.waves_enabled = false
			hud.show_fps = true
			_refill_battle()
		"likes100k":
			sim.submit_event(source.like(source.new_viewer(), 100000))
		"gift":
			sim.waves_enabled = false
			for i in 3:
				sim.submit_event(source.chat(source.new_viewer()))
		"troll":
			for i in 14:
				sim.submit_event(source.chat(source.new_viewer()))
			sim.wave_number = 3
		"tingkat":
			# Tiga tingkat berdampingan, lalu versi emas dari gift. Hanya untuk melihat model.
			sim.waves_enabled = false
			for i in 6:
				var person := source.new_viewer()
				var soldier := sim.add_test_soldier(person.user_id, person.name, Vector2(-4.0 + i * 1.6, -3.0), i % 3 + 1)
				soldier.gift_look = i >= 3
		"batas":
			# Satu prajurit tepat di dalam dan satu tepat di luar area hantaman troll.
			sim.waves_enabled = false
			sim.add_troll().pos = Vector2(0, -4.0)
			sim.fx.clear() # tanpa spanduk yang menutupi troll
			for i in 2:
				var person := source.new_viewer()
				var gap := Config.TROLL_SLAM_RADIUS + (-0.05 if i == 0 else 0.05)
				sim.add_test_soldier(person.user_id, person.name, Vector2(gap * (i * 2 - 1), -4.0))
		"perisai":
			sim.waves_enabled = false
			for i in 2:
				var person := source.new_viewer()
				sim.add_test_soldier(person.user_id, person.name, Vector2(-2.0 + i * 4.0, -3.5))
			var first := source.like(source.viewer(1), 19)
			# Detik ke-4 mengirim ulang ID event yang sama; tidak boleh menambah progres.
			_shield_script = [
				{"at": 2.0, "event": first}, {"at": 4.0, "event": first},
				{"at": 6.0, "event": source.like(source.viewer(1), 1)},
				{"at": 12.0, "event": source.like(source.viewer(1), 50)},
			]
		"10k":
			_crowd = true
			hud.show_fps = true
		"demo", "runtuh":
			_auto = _args.scenario == "demo"
			for i in 12:
				sim.submit_event(source.chat(source.new_viewer()))
			if _args.scenario == "runtuh":
				sim.skip_to_heavy_wave()
	# Tangkapan layar tanpa GPU: lewati menggambar sampai menjelang diambil. Pakai --fixed-fps.
	if _args.has("shot"):
		RenderingServer.render_loop_enabled = false


## Menjaga 30 prajurit dan 30 zombie tetap aktif selama uji tampilan.
func _refill_battle() -> void:
	while sim.soldiers.size() < 30:
		var person := source.new_viewer()
		sim.add_test_soldier(person.user_id, person.name, Vector2(randf_range(-4.5, 4.5), randf_range(-5, -1)))
	while sim.zombies.size() < 30:
		sim.add_zombie(Vector2(randf_range(-4.5, 4.5), randf_range(-13, -7)))


func _process(delta: float) -> void:
	_elapsed += delta
	if not _paused and not _stopped:
		_accumulator += minf(delta, 0.25) * _speed
		while _accumulator >= Config.TICK:
			_accumulator -= Config.TICK
			if _args.get("scenario", "") == "30v30":
				_refill_battle()
			_scripted_events()
			if _auto:
				_simulate_audience()
			if _crowd:
				_simulate_crowd()
			if _tapping:
				_simulate_taps()
			sim.tick()
			_route_fx()
	else:
		_route_fx()
	var alpha := _accumulator / Config.TICK
	var view_delta := 0.0 if _paused or _stopped else delta * _speed
	world.refresh(alpha, view_delta)
	hud.curtain = _stopped
	hud.refresh(alpha, view_delta, delta)
	# Tombol "Coba suara" tetap berfungsi saat jeda, tetapi narator tidak memulai kalimat baru.
	voice.advance(delta, not _paused and not _stopped)
	sfx.duck(voice.speaking(), delta)
	if quality.sample(delta):
		world.set_quality(quality.level)
	if store != null:
		_save_timer += delta
		if _save_timer >= SAVE_INTERVAL:
			_save_timer = 0.0
			store.save_later(sim.snapshot())
	if host.visible:
		host.refresh(sim, {"stopped": _stopped, "paused": _paused, "muted": narrator.muted,
			"comments": narrator.read_comments, "voice": voice.status(), "line": voice.last_line,
			"waiting": narrator.waiting(), "quality": quality.label(),
			"saving": store.status if store != null else "mati untuk skenario uji"}, _recent, delta)
	if _args.has("seconds"):
		_measure(delta)


## Kelanjutan skenario yang bergantung pada keadaan permainan.
func _scripted_events() -> void:
	if _script_done:
		return
	match _args.get("scenario", ""):
		"likes100k":
			# Like tambahan setelah jatah damage gelombang habis.
			if sim.grandpas_resting():
				_script_done = true
				sim.submit_event(source.like(source.viewer(1), 7))
		"semburan":
			if sim.tick_count % 50 == 0:
				for number in range(2, 9):
					sim.submit_event(source.like(source.viewer(number), 1))
			if sim.time >= 24.0 and sim.tick_count % 150 == 0:
				sim.submit_event(source.gift(source.viewer(1), "donat"))
		"perisai":
			# Satu zombie untuk tiap prajurit supaya damage yang ditahan terlihat.
			while sim.zombies.size() < 2:
				sim.add_zombie(Vector2(randf_range(-3.0, 3.0), -6.0))
			if not _shield_script.is_empty() and sim.time >= _shield_script[0].at:
				sim.submit_event(_shield_script.pop_front().event)
		"gift":
			if sim.time >= 20.0:
				_script_done = true
				sim.submit_event(source.gift(source.viewer(2)))


func _simulate_audience() -> void:
	# Sekitar separuh penonton rajin tap, sisanya hanya memesan.
	for number in range(1, source.viewer_count() + 1, 2):
		if randf() < 0.02:
			sim.submit_event(source.like(source.viewer(number), randi_range(1, 8)))
	_auto_timer -= Config.TICK
	if _auto_timer > 0.0:
		return
	_auto_timer = randf_range(0.5, 1.5)
	sim.submit_event(source.like(source.viewer(1), randi_range(1, 12)))
	if randf() < 0.15:
		sim.submit_event(source.chat(source.viewer(randi_range(1, 25)), Simulator.COMMENTS.pick_random()))
	if source.viewer_count() < 25:
		sim.submit_event(source.chat(source.new_viewer()))
	else:
		sim.submit_event(source.chat(source.viewer(randi_range(1, 25))))


## 10.000 identitas yang ramai sekaligus: pesan, komentar, like, dan sesekali gift.
func _simulate_crowd() -> void:
	if randf() < 0.04: # kira-kira satu orang tiap 2,5 detik
		_resting_viewers_attack(1)
	for i in CROWD_EVENTS_PER_TICK:
		var person := source.viewer(randi_range(1, CROWD_VIEWERS))
		var roll := randf()
		if roll < 0.3:
			sim.submit_event(source.chat(person))
		elif roll < 0.45:
			sim.submit_event(source.chat(person, Simulator.COMMENTS.pick_random()))
		elif roll < 0.999:
			sim.submit_event(source.like(person, randi_range(1, 15)))
		else:
			sim.submit_event(source.gift(person, Config.GIFT_CATALOG.keys().pick_random()))


## Semua penonton yang punya prajurit tap terus, bergiliran supaya tidak serentak.
func _simulate_taps() -> void:
	for unit in sim.soldiers + sim.base:
		if (sim.tick_count + unit.id * 7) % TAP_EVERY_TICKS == 0:
			sim.submit_event(source.like({"user_id": unit.user_id, "name": unit.display_name}, 1))


func _everyone_taps() -> void:
	if not sim.tap_combat:
		_resting_viewers_attack(sim.resting.size())
		return
	for unit in sim.soldiers + sim.base:
		sim.submit_event(source.like({"user_id": unit.user_id, "name": unit.display_name}, 1))


func _resting_viewers_attack(count: int) -> void:
	var ids := sim.resting.keys()
	for unit in sim.base:
		ids.append(unit.user_id)
	for user_id: String in ids.slice(0, count):
		sim.submit_event(source.chat(source.viewer(int(user_id.trim_prefix("sim-user-"))), "serang"))


func _route_fx() -> void:
	for item in sim.fx:
		world.handle_fx(item)
		hud.handle_fx(item)
		_narrate(item)
		if item.type in ["joined", "comment", "gift"]:
			_remember_viewer(item.user_id, item.name)
		match item.type:
			"throw": sfx.play("throw")
			"throw_hit": sfx.play("impact")
			"wall_hit": sfx.play("wall", 0.25)
			"hit": sfx.play(["impact", "iron", "chop"][item.unit.tier - 1], 0.25)
			"bite": sfx.play("groan", 0.9)
			"zombie_down": sfx.play("pop")
			"soldier_down": sfx.play("down", 0.3)
			"troll_windup": sfx.play("windup")
			"mutate", "gift_mutate": sfx.play("mutate")
			"evolve": sfx.play("evolve", 0.4)
			"shield": sfx.play("shield")
			"joined": sfx.play("join")
			"wave_won": sfx.play("win")
			"troll": sfx.play("roar")
			"slam", "ulti": sfx.play("slam")
			"ulti_charge": sfx.play("windup")
			"phase":
				if item.phase in [GameSim.Phase.CRITICAL, GameSim.Phase.COLLAPSED]:
					sfx.play("alarm")
	sim.fx.clear()
	if sim.phase == GameSim.Phase.REBUILD:
		sfx.play("hammer", 0.45)


func _narrate(item: Dictionary) -> void:
	match item.type:
		"joined": narrator.order(item.user_id, item.name)
		"comment": narrator.comment(item.user_id, item.name, item.text)
		"gift": narrator.gift(item.user_id, item.name)
		"evolve": narrator.story("%s berevolusi menjadi %s!" % [item.name, Config.TIERS[item.tier - 1].name], item.user_id)
		"retire": narrator.rest(item.user_id, item.name)
		"troll": narrator.alert("Giant Troll mendekati kampung! Pasukan bersiap!")
		"wave_won": narrator.story("Gelombang %d menang!%s" % [item.wave, " Zombie berikutnya lebih banyak." if item.harder else ""])
		"phase":
			match item.phase:
				GameSim.Phase.CRITICAL: narrator.alert("Tembok kritis! Pasukan bertahan!")
				GameSim.Phase.COLLAPSED: narrator.alert("Kampung runtuh! Ayo mengungsi!")
				GameSim.Phase.ALL_CLEAR: narrator.alert("Akhirnya zombie pergi. Ayo bangun lagi!")


## Daftar pendek untuk tombol blokir di panel host.
func _remember_viewer(user_id: String, safe_name: String) -> void:
	_recent = _recent.filter(func(person: Dictionary) -> bool: return person.user_id != user_id)
	_recent.push_front({"user_id": user_id, "name": safe_name, "blocked": false})
	while _recent.size() > HostPanel.RECENT:
		# Yang diblokir tetap di daftar supaya bisa dibuka lagi.
		var last := _recent.size() - 1
		while last > 0 and _recent[last].blocked:
			last -= 1
		if last == 0:
			break
		_recent.remove_at(last)


func _on_block(user_id: String, blocked: bool) -> void:
	if blocked:
		sim.block_user(user_id)
		narrator.forget(user_id)
		voice.stop()
		hud.clear_feed()
	else:
		sim.unblock_user(user_id)
	for i in _recent.size():
		if _recent[i].user_id == user_id:
			_recent[i] = {"user_id": user_id, "name": _recent[i].name, "blocked": blocked}


func _on_host_action(action: String) -> void:
	match action:
		"stop":
			_stopped = not _stopped
			sim.accepting = not _stopped
			narrator.clear()
			voice.stop()
		"pause":
			_paused = not _paused
			if _paused:
				voice.stop()
		"mute":
			narrator.mute(not narrator.muted)
			voice.stop()
		"comments":
			narrator.read_comments = not narrator.read_comments
			narrator.forget_comments()
		"gift":
			# Visual saja, mati, lalu uji tempur untuk simulator.
			if sim.gift_combat:
				sim.gift_combat = false
			elif sim.gift_enabled:
				sim.gift_enabled = false
			else:
				sim.gift_enabled = true
				sim.gift_combat = sim.tap_combat
		"quality":
			quality.next_mode()
			world.set_quality(quality.level)
		"erase":
			_on_action("reset")
			sim.profiles.clear()
			sim.best_wave = 0
			if store != null:
				store.erase()
		"reset":
			_on_action("reset")


func _on_action(action: String) -> void:
	match action:
		"join1", "join10", "join100":
			for i in int(action.trim_prefix("join")):
				sim.submit_event(source.chat(source.new_viewer()))
		"like5", "like100":
			sim.submit_event(source.like(source.viewer(1), int(action.trim_prefix("like"))))
		"like100k":
			sim.submit_event(source.like(source.viewer(1), 100000))
		"likeA1", "likeA19":
			sim.submit_event(source.like(source.viewer(1), int(action.trim_prefix("likeA"))))
		"likeB20":
			sim.submit_event(source.like(source.viewer(2), 20))
		"gift":
			var number := randi_range(1, source.viewer_count()) if source.viewer_count() > 0 else 0
			sim.submit_event(source.gift(source.viewer(number) if number > 0 else source.new_viewer()))
		"comment", "badcomment":
			var texts := Simulator.COMMENTS if action == "comment" else Simulator.BAD_COMMENTS
			sim.submit_event(source.chat(source.viewer(randi_range(1, maxi(1, source.viewer_count()))), texts.pick_random()))
		"again":
			for number in range(1, source.viewer_count() + 1):
				sim.submit_event(source.chat(source.viewer(number)))
		"attack":
			_everyone_taps()
		"taps":
			_tapping = not _tapping
			panel.show_taps(_tapping)
		"tapA", "tapB":
			sim.submit_event(source.like(source.viewer(1 if action == "tapA" else 2), 1))
		"chatA", "chatB":
			sim.submit_event(source.chat(source.viewer(1 if action == "chatA" else 2), "serang"))
		"giftA_mawar", "giftA_donat", "giftA_galaksi", "giftB_mawar", "giftB_donat", "giftB_galaksi":
			sim.submit_event(source.gift(source.viewer(1 if action[4] == "A" else 2), action.get_slice("_", 1)))
		"auto":
			_auto = not _auto
		"crowd":
			_crowd = not _crowd
		"wave":
			sim.start_wave_now()
		"heavy":
			sim.skip_to_heavy_wave()
		"troll":
			sim.summon_troll()
		"breach":
			sim.break_wall()
		"pause":
			_paused = not _paused
		"speed":
			_speed = 4 if _speed == 1 else 1
		"reset":
			_auto = false
			_crowd = false
			_tapping = false
			panel.show_taps(false)
			_paused = false
			_stopped = false
			# Skenario dari baris perintah berhenti di sini, termasuk event yang belum terkirim.
			_args.erase("scenario")
			_shield_script.clear()
			# Pilihan aman host, tingkat penonton, dan rekor tetap berlaku di sesi berikutnya.
			var gift_enabled := sim.gift_enabled
			var gift_combat := sim.gift_combat
			var blocked := sim.blocked_users
			var profiles := sim.profiles
			var best_wave := sim.best_wave
			_new_session()
			sim.gift_enabled = gift_enabled
			sim.gift_combat = gift_combat and sim.tap_combat
			sim.blocked_users = blocked
			sim.profiles = profiles
			sim.best_wave = best_wave


## Klik di layar game meniru tap semua penonton. Panel simulator menahan kliknya sendiri.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and sim.tap_combat:
		_everyone_taps()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F1: panel.visible = not panel.visible
			KEY_F2: hud.show_fps = not hud.show_fps
			KEY_F3:
				if host.visible:
					host.hide()
				else:
					_show_host()
			KEY_SPACE: _paused = not _paused


func _measure(delta: float) -> void:
	if _elapsed > 1.0:
		_frame_times.append(delta)
	var shot_at := float(_args.get("shot-at", "1"))
	if _args.has("shot") and _elapsed >= shot_at - 0.2:
		RenderingServer.render_loop_enabled = true
	if _args.has("shot") and not _shot_taken and _elapsed >= shot_at:
		_shot_taken = true
		get_viewport().get_texture().get_image().save_png(_args.shot)
	if _elapsed < float(_args.seconds):
		return
	_frame_times.sort()
	var count := _frame_times.size()
	var total := 0.0
	for value in _frame_times:
		total += value
	if count > 0:
		@warning_ignore("integer_division")
		print("frame=%d fps_rata=%.1f fps_median=%.1f fps_1%%_terendah=%.1f draw_call=%d prajurit=%d zombie=%d" % [
			count, count / total, 1.0 / _frame_times[count / 2], 1.0 / _frame_times[mini(count - 1, count * 99 / 100)],
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), sim.soldiers.size(), sim.zombies.size()])
	get_tree().quit()
