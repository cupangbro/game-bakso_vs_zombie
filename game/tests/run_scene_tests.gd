extends SceneTree
## Uji scene lengkap lewat tombol simulator, tanpa jendela:
## godot --headless --path game --script res://tests/run_scene_tests.gd

const Main := preload("res://view/main.gd")

var _failures := 0


func _initialize() -> void:
	await process_frame
	await _test_reset_stops_scenario("perisai", 3.0)
	await _test_reset_stops_scenario("gift", 3.0)
	await _test_reset_stops_scenario("30v30", 1.0)
	await _test_reset_stops_scenario("demo", 3.0)
	await _test_reset_stops_scenario("likes100k", 3.0)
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
