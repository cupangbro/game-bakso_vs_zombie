extends SceneTree
## Laporan, bukan uji lulus/gagal: gelombang dengan pemain yang aktif lewat tap, tanpa lalu dengan gift.
## godot --headless --path game --script res://tests/tap_report.gd

const Config := preload("res://core/config.gd")
const GameSim := preload("res://core/game_sim.gd")
const Simulator := preload("res://adapters/simulator.gd")


func _init() -> void:
	print("Dua pemain, gelombang 1, tap setiap 5 detik")
	for gifts: bool in [false, true]:
		_two_players(gifts)
	print("Sampai runtuh; sebagian penonton rajin tap, yang lain tidak pernah")
	for viewers: int in [5, 10, 20, 60]:
		for share: int in [50, 100]:
			var results: Array[String] = []
			for gifts: bool in [false, true]:
				results.append(("gift: " if gifts else "tanpa gift: ") + _until_collapse(viewers, share, gifts))
			print("%d penonton, %d%% tap | %s" % [viewers, share, " | ".join(results)])
	quit()


func _two_players(gifts: bool) -> void:
	var sim := GameSim.new(1)
	sim.tap_combat = true
	sim.gift_combat = true
	var source := Simulator.new()
	for i in 2:
		sim.submit_event(source.chat(source.new_viewer()))
	while sim.wave_number == 1 and sim.phase != GameSim.Phase.COLLAPSED and sim.time < 300.0:
		if sim.tick_count % 50 == 0:
			for number in [1, 2]:
				sim.submit_event(source.like(source.viewer(number), 1))
				sim.submit_event(source.chat(source.viewer(number)))
		# Pemain 1 mengirim Donat setiap 30 detik selama gelombang.
		if gifts and sim.phase != GameSim.Phase.NORMAL and sim.tick_count % 300 == 250:
			sim.submit_event(source.gift(source.viewer(1), "donat"))
		sim.tick()
		sim.fx.clear()
	var parts: Array[String] = []
	for person: Dictionary in sim.contribution.values():
		parts.append("%s pukulan %d, kuah %d" % [person.name, person.melee, person.ulti])
	print("  %s: %s pada %d dtk, tembok %d | %s" % ["dengan gift" if gifts else "tanpa gift",
			"menang" if sim.wave_number > 1 else "runtuh", sim.time, sim.wall_hp, " | ".join(parts)])


func _until_collapse(viewers: int, share: int, gifts: bool) -> String:
	var sim := GameSim.new(1)
	sim.tap_combat = true
	sim.gift_combat = true
	var source := Simulator.new()
	while sim.phase != GameSim.Phase.COLLAPSED and sim.time < 900.0:
		for number in range(1, viewers + 1):
			if (sim.tick_count + number) % 20 == 0:
				sim.submit_event(source.chat(source.viewer(number)))
			if number * 100 <= viewers * share and (sim.tick_count + number * 7) % 50 == 0:
				sim.submit_event(source.like(source.viewer(number), 1))
		# Satu dari sepuluh penonton (paling sedikit satu) mengirim Donat setiap 30 detik.
		if gifts and sim.tick_count % 300 == 250:
			for number in range(1, maxi(1, roundi(viewers / 10.0)) + 1):
				sim.submit_event(source.gift(source.viewer(number), "donat"))
		sim.tick()
		sim.fx.clear()
	return "G%d %d dtk" % [sim.wave_number, sim.time]
