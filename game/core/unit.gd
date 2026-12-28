extends RefCounted
## Pelanggan/prajurit atau zombie. Data saja; tampilan membacanya dari luar.

enum State { WALKING_IN, QUEUED, ORDERING, EATING, MUTATING, DEPLOYING, FIGHTING, ZOMBIE_ADVANCING, ZOMBIE_LEAVING, RETIRING, IN_BASE }

var id := 0
var user_id := ""
var display_name := ""
var is_zombie := false
var is_troll := false
## Jarak tambahan karena ukuran tubuh.
var radius := 0.0
var state := State.QUEUED
var pos := Vector2.ZERO
var prev_pos := Vector2.ZERO
var hp := 0
var max_hp := 0
var timer := 0.0
var attack_timer := 0.0
var target: RefCounted = null
var attackers := 0
## Sudah dalam jarak pukul sasarannya.
var engaged := false
## Dorongan kerumunan yang dihaluskan antar-tick.
var push := Vector2.ZERO
var slot := -1
var fighting_since := 0.0
## Prajurit yang sedang pulang: sudah sampai gerbang, dan sudah mengetik "serang".
var past_gate := false
var wants_back := false
## 1 sampai Config.TIERS.size().
var tier := 1
## Sisa waktu animasi naik tingkat.
var evolve_timer := 0.0
## Hanya troll: ID pemain yang pernah memukulnya.
var hit_by := {}
## Sisa jendela serang dari tap dan dari gift, dalam tick. Hanya berkurang saat di lapangan.
var tap_left := 0
var gift_left := 0
## Pulang karena digantikan, jadi tidak bisa langsung berbalik.
var rotated := false
## Tempat berdiri di markas; -1 bila tidak kebagian dan hanya disebut jumlahnya.
var base_slot := -1
var ulti_pending := 0
var ulti_timer := 0
var gift_look := false
## Sisa waktu animasi mutasi kosmetik. Tidak mengubah state atau statistik.
var gift_timer := 0.0

## Like personal menuju perisai berikutnya (GDD §6).
var shield_likes := 0
## Tick terakhir yang masih dilindungi perisai.
var shield_until := -1


func is_soldier() -> bool:
	return state == State.MUTATING or state == State.DEPLOYING or state == State.FIGHTING \
			or state == State.RETIRING or state == State.IN_BASE


func attack_ticks() -> int:
	return maxi(tap_left, gift_left)
