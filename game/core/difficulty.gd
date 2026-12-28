extends RefCounted
## Kesulitan otomatis (GDD §8). Naik setelah kemenangan yang mudah, berdasarkan rata-rata
## beberapa gelombang terakhir. Tidak pernah turun karena penonton pergi atau gelombang sulit;
## hanya kampung runtuh yang mengembalikannya ke awal. Nominal gift tidak dipakai.

const Config := preload("res://core/config.gd")

var percent := 100

var _recent: Array[Vector2] = [] # x: waktu / anggaran waktu, y: damage tembok / HP tembok


func reset() -> void:
	percent = 100
	_recent.clear()


## Mencatat kemenangan dan mengembalikan kenaikan persen untuk gelombang berikutnya.
func record_win(time_ratio: float, wall_loss: float) -> int:
	_recent.append(Vector2(time_ratio, wall_loss))
	if _recent.size() > Config.DIFFICULTY_WINDOW:
		_recent.pop_front()
	var average := Vector2.ZERO
	for result in _recent:
		average += result / _recent.size()
	var step := 0
	if average.x < 0.4 and average.y < 0.1:
		step = 20
	elif average.x < 0.7 and average.y < 0.3:
		step = 10
	var before := percent
	percent = mini(percent + step, Config.DIFFICULTY_MAX_PERCENT)
	return percent - before


## Waktu wajar: sampai zombie terakhir tiba, ditambah waktu menghabiskan HP dengan pasukan kecil.
static func time_budget(zombies: int, spawn_interval: float, total_hp: int) -> float:
	var arrival := (Config.CHASE_LIMIT_Y - Config.SPAWN_Y) / Config.ZOMBIE_SPEED
	return zombies * spawn_interval + arrival + float(total_hp) / Config.DIFFICULTY_REFERENCE_DPS
