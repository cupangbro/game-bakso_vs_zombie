extends RefCounted
## Semua angka P0 yang bisa diubah saat playtest. Statusnya usulan (GDD §6, §7A, §20)
## kecuali rasio like: 5 like = 1 kredit = 25 damage potensial.

const TICK := 0.1

# Duo Kakek (GDD §6)
const LIKES_PER_CREDIT := 5
const DAMAGE_PER_CREDIT := 25
const THROW_INTERVAL_TICKS := 5 # 500 ms, total untuk kedua kakek
const THROW_SMALL := 25 # lemparan biasa; yang besar (THROW_DAMAGE_CAP) hanya saat harus cepat
const THROW_MAX_GAP_TICKS := 50 # jeda terlama saat jatah gelombang disebar
const THROW_FLIGHT_TICKS := 4
const THROW_SPLASH_RADIUS := 3.5
const WAVE_LIKE_PERCENT := 15 # sebelumnya 30
const THROW_DAMAGE_CAP := 50 # sebelumnya 100

# Perisai dari like per pemain (GDD §6). Baru untuk simulator, belum untuk LIVE.
const SHIELD_LIKES := 20
const SHIELD_TICKS := 30 # 3 detik
const SHIELD_COOLDOWN_TICKS := 300 # 30 detik, dihitung sejak perisai aktif

# Gelombang: tiga tetap, lalu gelombang berat yang membesar sampai kampung runtuh
const WAVES: Array[int] = [10, 14, 10, 24]
const TROLLS: Array[int] = [0, 0, 1, 1] # per gelombang; bertambah 1 setiap gelombang berat berikutnya
const WAVE_LABELS: Array[String] = ["ringan", "ringan", "medium", "berat"]
const HEAVY_WAVE_GROWTH := 12
const FIRST_WAVE_DELAY := 20.0
const WAVE_REST := 10.0
const RESUME_DELAY := 45.0 # setelah progres dipulihkan, waktu bagi penonton untuk memesan lagi
const SPAWN_INTERVAL_NORMAL := 1.0
const SPAWN_INTERVAL_HEAVY := 0.6

# Kesulitan otomatis (GDD §8): jumlah zombie dikali persen ini, HP tiap zombie tetap.
const DIFFICULTY_WINDOW := 3
const DIFFICULTY_MAX_PERCENT := 300
const DIFFICULTY_REFERENCE_DPS := 20.0 # setara dua prajurit biasa

# Batas unit (GDD §20)
const MAX_SOLDIERS := 100
const MAX_ZOMBIES := 100
const MAX_VISIBLE_CUSTOMERS := 30
const MAX_PENDING := 500
const MAX_ENTRIES_PER_SECOND := 5
const MAX_REMEMBERED_EVENTS := 20000
const MAX_CACHED_NAMES := 20000
const MAX_COUNT_PER_EVENT := 1000000

# Warung (GDD §7A): 5 pelanggan sekaligus, 5 detik per pelanggan
const SERVING_SLOTS := 5
const ORDER_TIME := 1.0
const EAT_TIME := 4.0
const MUTATE_TIME := 1.5
const REJOIN_COOLDOWN := 10.0

# Tingkat mutasi (GDD §5). Dibuka lewat XP gratis; gift tidak memengaruhi statistik.
const TIERS: Array[Dictionary] = [
	{"name": "Prajurit Biasa", "hp": 100, "damage": 10, "xp": 0},
	{"name": "Prajurit Besi", "hp": 140, "damage": 14, "xp": 30},
	{"name": "Berserker", "hp": 180, "damage": 18, "xp": 80},
]
const XP_FIGHT := 10 # ikut memukul zombie di gelombang itu, menang atau kalah
const XP_WIN := 10
const XP_TROLL := 20 # ikut memukul troll yang kalah
const EVOLVE_TIME := 1.2 # hanya animasi

# Bergantian saat lapangan penuh dan masih ada yang menunggu (GDD §15, disetujui Rian)
const MIN_DUTY_TIME := 45.0 # lama bertempur sebelum boleh digantikan
const MAX_RETIRING := 5
const RETIRE_SPEED := 5.0
const HOME := Vector2(4.6, 2.4) # dekat rumah; x dicerminkan untuk sisi kiri

# Serangan dari tap dan gift (GDD §4A), hanya untuk simulator. Dalam tick, 10 tick = 1 detik.
const TAP_TICKS := 80
enum Gift { SMALL, DONUT, BIG }
const GIFT_TICKS: Array[int] = [100, 200, 300]
## Katalog sintetis, bukan daftar gift TikTok. Gift yang tidak terdaftar hanya mendapat efek visual.
const GIFT_CATALOG := {"mawar": Gift.SMALL, "kopi": Gift.SMALL, "donat": Gift.DONUT, "galaksi": Gift.BIG}
const MAX_BASE := 500 # prajurit yang menunggu di markas
const MAX_BASE_VISIBLE := 8 # sisanya masuk gerbang dan hanya disebut di panel

# Semburan Kuah, ulti dari Donat ke atas (GDD §4A). Semua angka usulan.
const ULTI_DAMAGE := 200 # satu anggaran untuk semua sasaran
const ULTI_WAVE_PERCENT := 25 # batas total semua ulti, dari HP gelombang
const ULTI_CHARGE_TICKS := 10
const ULTI_COOLDOWN_TICKS := 80 # jeda antar-ulti, berlaku untuk semua pemain
const ULTI_LENGTH := 9.0
const ULTI_HALF_WIDTH := 1.6
const ULTI_MAX_PENDING := 3 # per prajurit

# Tempur
const SOLDIER_HP := 100
const SOLDIER_SPEED := 3.0
const ZOMBIE_HP := 100
const ZOMBIE_DAMAGE_SOLDIER := 5
const ZOMBIE_DAMAGE_WALL := 2
const ZOMBIE_SPEED := 1.3
const CUSTOMER_SPEED := 3.5
const ATTACK_INTERVAL := 1.0
const MELEE_RANGE := 1.5
const PERSONAL_SPACE := 0.85
const MAX_PUSH := 0.12 # dorongan terjauh per tick, supaya kerumunan tidak melompat
const PUSH_SLACK := 0.08 # tumpang tindih sekecil ini dibiarkan, supaya tidak bergetar
const HOLD_RANGE := 0.5 # yang sudah bertarung tetap di tempat walau terdorong sejauh ini

# Giant Troll Grumblok (HP dan damage tembok 20/detik dari GDD §7 dan §7A; sisanya usulan)
const TROLL_HP := 1500
const TROLL_SPEED := 0.8
const TROLL_RADIUS := 1.2
const TROLL_FIGHT_Y := -5.2 # maju dulu sampai sini agar badannya tidak tertutup HUD
const TROLL_SLAM_INTERVAL := 3.0
const TROLL_WINDUP := 0.9
const TROLL_RECOVER := 0.5 # hanya pose; kepalan tertahan setelah hantaman
const TROLL_SLAM_RADIUS := 2.6
const TROLL_DAMAGE_SOLDIER := 20
const TROLL_DAMAGE_WALL := 60 # per hantaman, setara 20 per detik

# Tembok (GDD §7A)
const WALL_HP := 1000
const WALL_REGEN_DELAY := 5.0
const WALL_REGEN_PERCENT := 1
const WALL_CRITICAL_PERCENT := 30

# Runtuh dan bangun kembali (GDD §9)
const EVACUATE_TIME := 8.0
const RAID_TIME := 30.0
const ALL_CLEAR_TIME := 5.0
const REBUILD_TIME := 30.0

# Tata letak: x ke samping, y (Vector2) = kedalaman; zombie datang dari y negatif
const ARENA_HALF_WIDTH := 5.0
const SPAWN_Y := -17.0
const WALL_Y := 0.0
const GUARD_Y := -3.0
const CHASE_LIMIT_Y := -6.5
const ENTRANCE_Y := 13.0
const GATE := Vector2(0.0, 0.0)
const CART := Vector2(0.0, 3.6)

# Narator (GDD §12), dalam detik waktu nyata
const NARRATOR_GAP := 0.6
const NARRATOR_ROUTINE_GAP := 5.0
const NARRATOR_REST_GAP := 25.0
const NARRATOR_USER_GAP := 30.0
const NARRATOR_ALERT_AGE := 5.0
const NARRATOR_GIFT_AGE := 25.0
const NARRATOR_AGE := 12.0
const NARRATOR_QUEUE := 8
const NARRATOR_TIMEOUT := 12.0
