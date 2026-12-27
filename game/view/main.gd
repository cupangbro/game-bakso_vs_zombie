extends Node
## Menghubungkan simulator, GameSim, dan tampilan.
## Argumen setelah `--`: --scenario=30v30|likes100k|gift|troll|batas|perisai|demo|runtuh, --seconds=N, --shot=path.png, --shot-at=N

const Config := preload("res://core/config.gd")
const GameSim := preload("res://core/game_sim.gd")
const Hud := preload("res://view/hud.gd")
const Sfx := preload("res://view/sfx.gd")
const Simulator := preload("res://adapters/simulator.gd")
const SimulatorPanel := preload("res://view/simulator_panel.gd")
const WorldView := preload("res://view/world_view.gd")

var sim: GameSim
var source: Simulator
var world: WorldView
var hud: Hud
var sfx: Sfx
var panel: SimulatorPanel

var _accumulator := 0.0
var _speed := 1
var _paused := false
var _auto := false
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
	_new_session()
	panel = SimulatorPanel.new()
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	layer.add_child(panel)
	panel.action.connect(_on_action)
	panel.visible = not _args.has("scenario") or _args.has("panel")
	_start_scenario()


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
	sim = GameSim.new(randi())
	source = Simulator.new()
	world = WorldView.new()
	add_child(world)
	world.setup(sim)
	hud = Hud.new()
	add_child(hud)
	hud.setup(sim, world)
	_accumulator = 0.0


func _start_scenario() -> void:
	match _args.get("scenario", ""):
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
	if not _paused:
		_accumulator += minf(delta, 0.25) * _speed
		while _accumulator >= Config.TICK:
			_accumulator -= Config.TICK
			if _args.get("scenario", "") == "30v30":
				_refill_battle()
			_scripted_events()
			if _auto:
				_simulate_audience()
			sim.tick()
			_route_fx()
	else:
		_route_fx()
	var alpha := _accumulator / Config.TICK
	var view_delta := 0.0 if _paused else delta * _speed
	world.refresh(alpha, view_delta)
	hud.refresh(alpha, view_delta)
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
	_auto_timer -= Config.TICK
	if _auto_timer > 0.0:
		return
	_auto_timer = randf_range(0.5, 1.5)
	sim.submit_event(source.like(source.viewer(1), randi_range(1, 12)))
	if source.viewer_count() < 25:
		sim.submit_event(source.chat(source.new_viewer()))
	else:
		sim.submit_event(source.chat(source.viewer(randi_range(1, 25))))


func _route_fx() -> void:
	for item in sim.fx:
		world.handle_fx(item)
		hud.handle_fx(item)
		match item.type:
			"throw": sfx.play("throw")
			"throw_hit": sfx.play("impact")
			"wall_hit": sfx.play("wall", 0.25)
			"hit": sfx.play("impact", 0.3)
			"mutate", "gift_mutate": sfx.play("mutate")
			"shield": sfx.play("shield")
			"joined": sfx.play("join")
			"wave_won": sfx.play("win")
			"troll": sfx.play("roar")
			"slam": sfx.play("slam")
			"phase":
				if item.phase in [GameSim.Phase.CRITICAL, GameSim.Phase.COLLAPSED]:
					sfx.play("alarm")
	sim.fx.clear()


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
		"again":
			for number in range(1, source.viewer_count() + 1):
				sim.submit_event(source.chat(source.viewer(number)))
		"auto":
			_auto = not _auto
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
			_paused = false
			# Skenario dari baris perintah berhenti di sini, termasuk event yang belum terkirim.
			_args.erase("scenario")
			_shield_script.clear()
			_new_session()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F1: panel.visible = not panel.visible
			KEY_F2: hud.show_fps = not hud.show_fps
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
