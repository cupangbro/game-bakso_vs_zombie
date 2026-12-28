extends RefCounted
## Akuntansi like Duo Kakek. Integer murni supaya selalu bisa direkonsiliasi:
## floor(accepted_likes / 5) * 25 == applied_total + reserve + in_flight

const Config := preload("res://core/config.gd")

var accepted_likes := 0
var remainder := 0
var reserve := 0
var in_flight := 0
var applied_total := 0
var wave_id := 0
var wave_budget := 0
var wave_applied := 0


func add_likes(count: int) -> void:
	if count <= 0:
		return
	accepted_likes += count
	var total := remainder + count
	@warning_ignore("integer_division")
	reserve += (total / Config.LIKES_PER_CREDIT) * Config.DAMAGE_PER_CREDIT
	remainder = total % Config.LIKES_PER_CREDIT


func start_wave(total_enemy_hp: int) -> void:
	wave_id += 1
	wave_applied = 0
	@warning_ignore("integer_division")
	wave_budget = total_enemy_hp * Config.WAVE_LIKE_PERCENT / 100


func end_wave() -> void:
	wave_id += 1
	wave_budget = 0


## Mengambil paket damage untuk satu lemparan, atau 0 bila belum boleh melempar.
func take_packet(slot_cap: int) -> int:
	if reserve < Config.DAMAGE_PER_CREDIT:
		return 0
	var packet := mini(reserve, mini(slot_cap, wave_budget))
	if packet <= 0:
		return 0
	# Di bawah 25 hanya boleh jika itu sisa jatah gelombang (GDD §6, lemparan terakhir).
	if packet < Config.DAMAGE_PER_CREDIT and packet != wave_budget:
		return 0
	reserve -= packet
	in_flight += packet
	wave_budget -= packet
	return packet


## Menutup satu lemparan. Bagian yang tidak mengenai target kembali ke cadangan.
func settle(packet: int, applied: int, packet_wave_id: int) -> void:
	assert(applied >= 0 and applied <= packet)
	in_flight -= packet
	reserve += packet - applied
	applied_total += applied
	if packet_wave_id == wave_id:
		wave_budget += packet - applied
		wave_applied += applied


## Saldo yang tidak cocok (berkas disunting atau rusak) tidak dipakai.
func restore(saved: Dictionary) -> void:
	accepted_likes = saved.accepted_likes
	remainder = saved.remainder
	reserve = saved.reserve
	applied_total = saved.applied_total
	if not is_balanced() or remainder != accepted_likes % Config.LIKES_PER_CREDIT:
		accepted_likes = 0
		remainder = 0
		reserve = 0
		applied_total = 0


func is_balanced() -> bool:
	@warning_ignore("integer_division")
	var earned := (accepted_likes / Config.LIKES_PER_CREDIT) * Config.DAMAGE_PER_CREDIT
	return earned == applied_total + reserve + in_flight
