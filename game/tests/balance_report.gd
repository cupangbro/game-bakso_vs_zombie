extends SceneTree
## Laporan, bukan uji lulus/gagal: gelombang berapa kampung runtuh untuk sejumlah penonton gratis.
## Setiap penonton memesan lagi begitu boleh, tanpa like. Persen adalah kesulitan tertinggi yang dicapai.
## godot --headless --path game --script res://tests/balance_report.gd

const GameSim := preload("res://core/game_sim.gd")
const Simulator := preload("res://adapters/simulator.gd")


func _init() -> void:
	for viewers in [0, 5, 10, 20, 30, 60]:
		var results: Array[String] = []
		for random_seed in [1, 2, 3]:
			var sim := GameSim.new(random_seed)
			var source := Simulator.new()
			var hardest := 100
			while sim.phase != GameSim.Phase.COLLAPSED and sim.time < 1800.0:
				if sim.tick_count % 20 == 0:
					for number in range(1, viewers + 1):
						sim.submit_event(source.chat(source.viewer(number)))
				sim.tick()
				hardest = maxi(hardest, sim.difficulty.percent)
				sim.fx.clear()
			var ending := "runtuh" if sim.phase == GameSim.Phase.COLLAPSED else "bertahan"
			results.append("%s G%d %d dtk, %d%%" % [ending, sim.wave_number, sim.time, hardest])
		print("%d penonton: %s" % [viewers, " | ".join(results)])
	quit()
