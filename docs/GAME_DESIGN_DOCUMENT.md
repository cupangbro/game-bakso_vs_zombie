# BAKSO MUTANT: ZOMBIE DEFENSE
## Game Design Document (GDD) & Proposal Review Lintas AI
**Versi:** 0.4 — batas damage like, siklus runtuh saat penonton turun, dan HP tembok

**Tanggal:** 27 Desember 2026

**Status:** Pra-produksi; belum ada game, integrasi TikTok, atau balancing yang teruji.  
**Nama game dan karakter:** sementara, memerlukan pemeriksaan orisinalitas dan merek sebelum peluncuran.

---

## 1. Tujuan proyek

Membangun game interaktif untuk TikTok LIVE yang mampu membuat penonton menjadi bagian dari dunia permainan secara real-time melalui komentar, like (tap layar), dan gift. Game harus menghibur meskipun penonton tidak memberikan gift, memiliki cerita yang terus berkembang, mendorong kunjungan ulang, dapat disiarkan dalam jangka panjang dengan pengawasan manusia, serta mematuhi kebijakan TikTok dan hak kekayaan intelektual.

**Genre:** simulasi usaha/warung bakso + tower defense + survival + community progression.

**Keunikan:** penonton menjelma menjadi pelanggan bakso, kemudian bermutasi menjadi prajurit untuk mempertahankan kampung dari zombie. Duo kakek abadi melakukan serangan komedi berbasis like. Kampung bisa tumbuh, runtuh, dan dibangun kembali; tukang bakso serta gerobaknya selalu selamat.

**Platform:** game desktop Godot dengan output siaran vertikal 9:16 untuk TikTok LIVE Studio atau OBS (sesuai akses resmi akun). Penonton cukup menggunakan fitur bawaan TikTok, tanpa instalasi aplikasi tambahan.

## 2. Kesepakatan desain utama

| Keputusan | Status |
|---|---|
| Komentar memunculkan pelanggan bernama sesuai username TikTok; pelanggan makan bakso dan menjadi prajurit | Disepakati |
| Gift memicu jenis bakso dan bentuk mutasi lebih spesial, dengan peningkatan kekuatan sesuai tier | Disepakati sebagai konsep; penggunaan di LIVE menunggu verifikasi kebijakan |
| Dua kakek berada di tembok, kekal, tak dapat diserang zombie, melempar barang acak berdasarkan like | Disepakati |
| 5 like = 1 kredit lemparan ekuivalen (25 damage); 4 hit dasar mengalahkan zombie terlemah. Batching visual saat lonjakan | Disepakati |
| Damage Duo Kakek dari like dibatasi per gelombang agar prajurit penonton tetap menentukan (§6) | Disepakati (v0.4); angka 15% masih usulan |
| Zombie/troll menyerang dan bisa menghancurkan kampung ketika pertahanan kalah | Disepakati |
| Kesulitan tidak diturunkan saat penonton berkurang; kampung boleh runtuh, lalu dibangun kembali dari level 1 (§8, §9) | Disepakati (v0.4) |
| Tembok memiliki HP dan pulih sendiri secara bertahap (§7A) | Disepakati (v0.4); angka masih usulan |
| Tukang bakso dan gerobak tidak mati/hancur; mengungsi, kemudian kembali berjualan | Disepakati |
| Level musuh meningkat mengikuti kemampuan pertahanan dan perkembangan permainan | Disepakati |
| Suara otomatis membacakan komentar dan berterima kasih atas gift | Disepakati dengan kebutuhan moderasi |
| Semua karakter dan aset harus orisinal atau berlisensi; bukan tiruan karakter yang telah ada | Disepakati |
| Godot (MIT, gratis) sebagai engine MVP; rate limiter sejak awal | Disepakati |
| Gift memicu animasi spesial sekaligus buff tempur, hanya selama sesi LIVE aktif; tidak persisten lintas LIVE | Disepakati sebagai desain; activation gate TikTok tetap berlaku |
| Dunia dapat dilanjutkan setelah sesi berhenti, tanpa membawa buff gift dari sesi sebelumnya | Rekomendasi teknis untuk memenuhi kebijakan non-persistence |
| Skalabilitas bertahap: Mini → offload → Studio jika bottleneck GPU/RAM | Strategi diterima; pembelian menunggu benchmark |
| Nama, statistik selain rasio lemparan, interval, profesi tambahan, batas teknis dan gaya visual akhir | Usulan; belum final |

## 3. Dunia permainan dan arah visual

- **Kampung Nusantara** menjadi identitas dunia yang disetujui. Warga dari berbagai daerah dan latar budaya Indonesia tinggal, berjualan, berteman dan bergotong royong menjaga kampung. Gerobak bakso menjadi tempat mereka bertemu. Kampung mencakup rumah penduduk, warung, jalan kampung, tembok pertahanan, gerbang, menara dan hutan tempat monster muncul.
- Tampilkan keberagaman melalui pakaian sehari-hari, benda yang dipakai warga dan kisah pribadi. Tinjau motif dan konteks penggunaannya bersama rujukan budaya sebelum pemodelan. Humor muncul dari kepribadian, persahabatan dan improvisasi warga. Saat variasi avatar pelanggan dikembangkan, setiap penampilan memiliki kesempatan dan kekuatan dasar yang setara. Variasi pelanggan mengikuti tahapan di §15.
- Gaya: stylized 3D cartoon/low-poly, komedi, cerah, siluet mudah dikenali di layar HP. Siang dan malam dapat berganti.
- Zombie: pendekatan humor dan keterbacaan bentuk ala genre tower defense kartun, termasuk inspirasi umum dari Plants vs. Zombies; **tidak** meniru karakter spesifik, pakaian, siluet, animasi, nama, artwork, UI, musik, atau level game tersebut.
- Jangan mengambil karakter dari Upin & Ipin, atau kartun/game lain. Dua kakek tidak menggunakan nama atau desain karakter existing, termasuk Atuk Somad.
- Pertarungan tanpa darah, mutilasi, organ tubuh, horor realistis, atau kekerasan yang terlalu intens. Monster yang kalah dapat hilang dalam kepulan asap, terjungkal secara komedi, atau berubah menjadi partikel.
- Buat character bible (turnaround, proporsi, warna, kostum, ekspresi), environment bible, dan daftar provenance aset. Semua aset buatan sendiri atau memiliki lisensi yang mencakup penggunaan komersial dan live streaming.
- Contoh nama sementara: Kakek Brontol dan Kakek Jebrag (perlu pengecekan merek/nama sebelum rilis).

## 4. Gameplay inti: dari komentar menjadi prajurit

1. Penonton menulis komentar, misalnya `bakso 1`; komentar pertama yang lolos moderasi dapat otomatis memunculkan pelanggan. Usulan: aktifkan mode semua komentar atau mode perintah, dengan satu perintah yang mudah untuk bergabung.
2. Sistem mengambil identitas stabil dari event yang sah dan menampilkan username yang telah difilter di atas karakter (bukan data pribadi tambahan).
3. Karakter muncul di pintu kampung, berjalan menuju warung, antre, memesan, menerima mangkuk, duduk/makan atau makan di area yang ditentukan.
4. Setelah makan, muncul animasi energi dan mutasi sesuai jenis bakso.
5. Pada eksperimen simulator, input tap atau perintah `serang` mengaktifkan serangan otomatis prajurit selama 8 detik. Saat waktu habis, prajurit berhenti menyerang dan kembali ke markas. Lihat §4A.
6. Penonton yang sama tidak membuat banyak avatar aktif. Komentar berikutnya dapat memesan lagi atau menjalankan perintah sesuai state. Jika gugur, ia bisa bergabung kembali secara gratis dengan cooldown yang wajar.
7. Simulator menguji serangan otomatis dari gift dan ulti Semburan Kuah sesuai §4A. Rancangan evolusi dari gift pada §5 mengikuti gerbang verifikasi tersendiri sebelum penggunaan LIVE.
8. XP, riwayat kunjungan dan prestasi dapat tersimpan; level serta status tempur sesi ditentukan aturan rebirth.

**State machine yang diusulkan:** OUTSIDE → QUEUED → ORDERING → EATING → MUTATING → DEPLOYING → FIGHTING → DEFEATED/RETURNING. Tambahkan EVACUATED saat kampung kalah. State hanya boleh diubah melalui transisi valid; gift atau komentar ketika animasi berjalan masuk antrean internal, bukan menyebabkan state rusak.

### Perintah tambahan (opsional, bukan wajib MVP)

| Perintah | Aksi |
|---|---|
| bakso 1 | Bergabung / memesan satu mangkuk |
| bakso 3 | Pesan tiga mangkuk; tidak membuat tiga avatar |
| bakso jumbo / pedas 5 / bungkus | Varian animasi pesanan |
| duduk / joget / profil | Aksi kosmetik atau tampilkan statistik |
| kerja / petani / builder | Membantu produksi dan pembangunan gratis |
| prajurit / panah / attack | Pilih peran atau aksi pertempuran |
| repair / heal / evakuasi | Aksi pertahanan atau keselamatan sesuai state |

Rekomendasi: cukup satu perintah bergabung untuk peluncuran. Tambahkan fitur lain setelah loop utama terbukti menarik. Hindari perintah berulang untuk mengejar angka komentar.

### 4A. Aktivasi serangan dari tap dan gift di simulator

Rian menyetujui aturan ini untuk satu paket playtest lokal. Avatar yang selesai bermutasi menunggu perintah di markas. Pertahankan satu avatar per pengguna dan aturan kapasitas lapangan.

- **Tap atau `serang`.** Saat game menerima like sah dengan ID pemain yang punya prajurit, aktifkan jendela serang **8 detik** untuk prajurit itu. Perintah chat `serang` mengaktifkan jendela yang sama secara gratis. Prajurit maju, memilih zombie, dan menyerang otomatis dengan interval serang sesuai tingkatnya. Tap baru menyegarkan timer ke 8 detik. Satu event like yang berisi banyak tap memberi satu penyegaran waktu. Hitung progres perisai dan cadangan Duo Kakek dari like sah sesuai §6. Deduplikasi event sebelum memproses ketiga efek.
- **Berhenti dan maju kembali.** Jika waktu tap dan gift sama-sama habis, prajurit berhenti memulai serangan baru dan kembali ke markas. Tandai statusnya sedang pulang atau istirahat. Tap atau `serang` saat pulang membuat prajurit yang sama berbalik. Setelah tiba di markas, input yang sama membuatnya maju lagi sesuai antrean kapasitas. Pertahankan HP dan tingkat avatar dalam siklus ini agar pulang-pergi tidak menjadi cara memulihkan HP instan.
- **Gift sintetis.** Untuk uji pertama, gift di bawah Donat memberi **10 detik**, Donat **20 detik**, dan gift di atas Donat **30 detik** serangan otomatis untuk avatar pengirim. Kelompokkan gift berdasarkan katalog sintetis yang dapat dikonfigurasi. Timer gift berjalan terpisah dari timer tap. Gift baru memakai nilai yang lebih besar antara sisa timer gift dan durasi gift baru. Satu combo gift menghasilkan satu aktivasi setelah deduplikasi. Gunakan avatar yang sudah dimiliki pemain untuk skenario ini.
- **Semburan Kuah.** Donat ke atas sekaligus memicu satu ulti asli. Prajurit mengumpulkan energi, lalu menembakkan gelombang kuah berpijar ke jalur zombie. Gunakan satu anggaran damage per ulti untuk semua target, termasuk Grumblok. Pada simulator, uji batas damage dan jeda antar-ulti sebagai angka balancing sementara. Ulangi gift berturut-turut di area yang sama untuk memastikan ulti tetap terbaca dan pertarungan gratis tetap layak.
- **Status dan batas sesi.** Tampilkan konfirmasi saat prajurit maju, timer serang yang terbaca di 9:16, dan status saat kembali. Hapus aktivasi tempur saat gugur, kampung runtuh atau sesi baru dimulai. Jeda host membekukan timer bersama simulasi. Like yang tidak memiliki ID pemain tetap dapat masuk perhitungan komunitas sesuai §6.
- **Integrasi LIVE.** Jalankan tap, gift dan ulti dengan event sintetis. Pertahankan `GIFT_VISUAL_ONLY` atau `GIFT_OFF` untuk produksi sampai atribusi ID, katalog gift yang berlaku, dan kelayakan like-to-damage serta gift-to-combat lolos gerbang §14A.

## 5. Sistem bakso, gift, dan mutasi — balancing v0.2

Tabel menggantikan angka v0.1; tujuh tingkatan dan identitas bakso tetap. Pemicu gift hanyalah kandidat konfigurasi dalam mode mitra/persetujuan yang sesuai, bukan katalog resmi atau harga final. Semua tier dapat dicapai melalui gameplay gratis.

| Tier | Pemicu gift usulan | Bakso / mutasi | HP | Damage/hit dasar | Interval serang | DPS dasar | Free XP kumulatif (usulan) |
|---|---|---|---:|---:|---:|---:|---:|
| 1 | Komentar gratis | Original / Prajurit biasa | 100 | 10 | 1 s | 10 | 0 |
| 2 | Mawar / 1–4 koin | Tetelan / Prajurit besi | 140 | 14 | 1 s | 14 | 30 |
| 3 | 5–19 koin | Urat Spesial / Berserker | 180 | 18 | 1 s | 18 | 80 |
| 4 | 20–99 koin | Mercon / Prajurit api | 230 | 24 | 1 s | 24 | 150 |
| 5 | 100–499 koin | Jumbo / Giant Knight | 300 | 30 | 1 s | 30 | 250 |
| 6 | 500–999 koin | Naga Legendaris / Dragon Warrior | 380 | 40 | 1 s | 40 | 400 |
| 7 | 1.000+ koin | Dewa / Legendary Titan | 500 | 50 | 1 s | 50 | 600 |

Tier tertinggi 5× HP dan DPS prajurit gratis, bukan 100× HP/150× Attack pada v0.1. Damage total termasuk skill maksimal kira-kira 6× efektivitas DPS dasar pada target netral (60 DPS sustained), bukan 6× per target dalam area. Tier tidak otomatis mendominasi: jangkauan, HP, skill, attack cadence dan positioning berbeda. Contoh: fire burn + damage terukur, Giant Knight area dengan damage dibagi, Naga serangan jarak jauh, Titan petir beberapa sasaran berbagi budget. Uji skill, effective HP dan counter secara terpisah; jangan menambah burst tanpa memperhitungkan budget damage.

Free XP: kontribusi aktif pertempuran, menyelesaikan wave, membantu rebuild; bukan jumlah komentar spam atau pengeluaran. Threshold XP di tabel hanyalah eksperimen; award awal contoh +10 partisipasi wave yang valid, +10 penyelesaian misi, +20 boss. Level komunitas dan tier yang diperoleh melalui XP gratis persisten; tier ekstra dari gift hanya berlaku selama sesi LIVE aktif yang sama (lihat §19). Pemain gratis dengan XP yang cukup dapat memilih bakso yang telah dibuka. Mutasi gift tidak mengandung janji barang/jasa, uang, permanensi atau akses eksklusif; hanya opsi reaksi konten/buff dalam siaran apabila diizinkan. Efek gift jangan menurunkan tier, buat duplikat atau stack tak terbatas. Deduplikasi gift ID, streak delta. Keputusan desain v0.3 menggantikan usulan satu wave/120 detik: buff bersifat sementara dalam satu sesi LIVE, berakhir paling lambat saat LIVE ditutup atau kampung runtuh; durasi yang lebih pendek jika diperlukan kebijakan platform. Aturan saat karakter gugur masih perlu diputuskan. Jelaskan durasi dan kondisi akhir sebelum reaksi gift diaktifkan. XP gratis dan sumber combat lain tetap tersedia.

Saat belum mendapat konfirmasi: mode default visual-only; nama, animasi bakso, transformasi kostum, parade atau ucapan terima kasih. Statistik combat ditentukan progres gratis. Feature flag server-side memisahkan `GIFT_VISUAL_ONLY`, `GIFT_COMBAT_APPROVED`, serta `GIFT_OFF`. Jangan menyebut gift sebagai pembelian kekuatan. Tidak ada uang, taruhan, loot box berbayar, atau hadiah yang dapat dicairkan.

**Status simulasi:** rasio tabel telah dihitung secara aritmetika. Uji aritmetika kredit like juga lulus untuk batch 13+7, 5, 100, 100.000, serta lima event kecil; konservasi reserve setelah damage diuji. Ini bukan uji event live atau simulasi engine. Belum ada benchmark atau playtest combat; nilai HP/DPS, XP, durasi dan tier perlu diuji. Tidak ada jaminan aturan TikTok mengizinkan mode combat.


## 6. Duo Kakek — Adaptive Throw Power (v0.2)

Kakek Brontol dan Kakek Jebrag tetap NPC kekal di atas tembok, tidak pernah menjadi target zombie. Item acak: sandal, gayung, piring, sendok, baskom, ember, centong. Jenis item kosmetik; kekuatan berasal dari kredit like sah, bukan random damage berbayar.

### Aturan inti
- 5 like terhitung = 1 kredit lemparan = 25 poin damage potensial. Zombie paling lemah tetap HP 100; 4 hit dasar tepat sasaran = kalah.
- Normal: 1 kredit menghasilkan 1 lemparan visual.
- Burst: beberapa kredit menjadi satu lemparan visual dengan daya gabungan. Maksimal 2 animasi lemparan/detik total dari dua kakek, bergantian slot 500 ms. Tidak ada flicker atau tambahan kecepatan ekstrem.
- Setiap like terhitung segera tercermin pada counter/energy bar; setiap 5 like menambah kredit tanpa bergantung pada frekuensi frame. Beritahu "daya lemparan xN". Tidak menjanjikan setiap like dunia nyata tercatat karena event platform mungkin dibatch/drop.
- Jika musuh tidak tersedia, simpan kredit sebagai cadangan. Tidak menampilkan damage fiktif.
- Contoh: 13 like = 2 kredit (50 potential damage), sisa 3 like; 7 like berikutnya menghasilkan 2 kredit tambahan (50).
- **Batas per gelombang (v0.4):** total damage aktual kedua kakek paling banyak 15% dari total HP musuh dalam gelombang itu, termasuk boss. Batas dihitung sekali saat gelombang mulai. Contoh level 1: total HP 1.000, batas kakek 150 damage, setara 6 lemparan dasar atau 30 like. Satu lemparan membawa paling banyak 50 damage. Rian menyetujui kedua batas untuk playtest P0. Satu lemparan membagikan maksimal 50 damage aktual ke seluruh sasarannya. Rasio 5 like = 25 damage potensial tetap berlaku.
- Saat batas tercapai, kakek berhenti melempar dan bergaya menyemangati sampai gelombang berikutnya. Like tetap dihitung dan masuk cadangan; HUD menjelaskan bahwa tenaga kakek disimpan.
- Agar tidak menjadikan satu projectile menghapus seluruh wave mendadak, gunakan juga cap damage aktual per slot sesuai threat budget. Kelebihan tetap tercatat dalam reserve, bukan dibuang. Saat wave berakhir, konversi reserve yang tersisa secara transparan menjadi resource repair/rebuild komunitas dengan rate dan batas yang ditentukan di playtest; tidak perlu meminta like tambahan. Aturan expiry jika ada harus ditampilkan. Rate dan batas konversi ke perbaikan masih terbuka. Simulator saat ini membawa sisa cadangan ke gelombang berikutnya.
- Overkill: gunakan damage aktual yang diperlukan target. Sisa damage dialihkan sebagai splash ke target yang sah, atau kembali ke cadangan sebagai damage points (bukan mengembalikan kredit bulat sehingga mengurangi/menambah nilai). Hindari accidental double credit.
- HUD: like diterima, kredit/sisa 0–4, damage reserve, efek xN, angka damage aktual per zombie (contoh −50, −25), dan indikator repair bila dialihkan. Gunakan agregasi floating combat text pada kelompok musuh agar tidak clutter.
- Untuk P0, gunakan efek lemparan biasa pada 25 poin dan efek jejak komedi pada 50 poin. Efek berdasarkan lonjakan like dapat dirancang sesudah P0. Semua animasi aman, no gore.
- Kakek bersembunyi saat kampung runtuh; selama jeda, reserve tetap terlihat dan berkontribusi secara transparan pada rebuild/gelombang selanjutnya sesuai aturan run.
- Gunakan mode like real hanya setelah pemeriksaan kebijakan; mode alternatif membebankan aksi dari gameplay/voting gratis yang sah, bukan spam atau auto-click.

### Implementasi (pseudocode)
```text
on_valid_like_delta(delta, event_id):
  deduplicate(event_id)
  total = remainder + delta
  reserve_damage += floor(total / 5) * 25
  remainder = total % 5
  accepted_likes += delta

on_wave_start(wave):
  wave_like_budget = floor(wave.total_enemy_hp * 15 / 100)

on_throw_slot(every 500ms):
  if valid_targets_empty or reserve_damage < 25: return
  packet = min(reserve_damage, 50, wave_like_budget)
  if packet <= 0: return
  if packet < 25 and packet != wave_like_budget: return
  reserve_damage -= packet
  visualize_throw(packet, next_grandfather, randomized_item)
  applied = distribute_damage_to_valid_targets(packet)
  reserve_damage += packet - applied
  wave_like_budget -= applied
  show_actual_combat_numbers(applied)
```

**Lemparan terakhir.** Jika cadangan minimal 25 dan jatah gelombang tersisa 1–24 poin, izinkan paket sebesar sisa jatah selama batas per slot mencukupi. Contoh uji dengan cadangan 25 dan jatah 10, target HP ≥10 menerima 10, cadangan menjadi 15 dan jatah menjadi 0. Bila hanya 6 yang mengenai target, cadangan menjadi 19 dan jatah tersisa 4. Tunggu kredit baru sebelum melempar lagi.

Catatan: `packet` dapat mencakup residual poin agar tidak hilang, tetapi jangan melempar bila reserve kurang dari 25 sebelum kredit baru tersedia. Simpan accounting integer atomik; setiap angka harus dapat direkonsiliasi: floor(total like / 5) × 25 = damage diterapkan + reserve + poin yang sudah ditransfer ke resource perbaikan (nilai ekuivalen). Cooldown hanya membatasi animasi, bukan penerimaan event. Race condition, disconnect/replay, overflow counter, dan cap harus diuji. Design tidak menghitung aktivitas palsu, tidak menyalahkan penonton, tidak menekan spam tap.

Satu detik dengan 100 like menghasilkan 500 poin potensial. Jika dua slot siap, musuh tersedia dan jatah gelombang cukup, dua lemparan dapat menerapkan paling banyak 100 damage. Sisanya tetap tercatat sebagai cadangan. Pada gelombang dengan total HP musuh 1.000, 100.000 like menghasilkan 500.000 poin potensial dengan batas 150 damage aktual sepanjang gelombang.

### Perisai dari like per pemain

- Rian menyetujui 20 like sah yang teratribusi ke ID pemain untuk mengaktifkan otomatis perisai pada prajurit aktif milik pemain itu. Perisai menahan damage tempur pada prajurit tersebut selama 3 detik. Cooldown 30 detik dimulai saat perisai aktif. HUD avatar menampilkan progres 0/20, perisai aktif dan waktu cooldown.
- Aturan awal untuk simulator. Deduplikasi event sebelum memperbarui saldo komunitas maupun progres personal. Batch yang melewati ambang memicu satu perisai. Progres personal dimulai kembali dari 0 sesudah cooldown. Selama cooldown, like tetap masuk cadangan Duo Kakek. ID stabil dipakai untuk menghubungkan event dengan avatar. Avatar yang gugur kehilangan perisai dan progresnya. Cooldown tetap berjalan untuk ID pemain sampai habis agar pemesanan ulang tidak mempercepat aktivasi. Reset sesi atau keruntuhan menghapus status perisai dan progres personal.
- Gunakan event sintetis terlebih dahulu. Like agregat tanpa atribusi pemain masih dapat diuji untuk Duo Kakek bila sumbernya sah. Aktifkan perisai personal di LIVE setelah verifikasi atribusi ID, jumlah like, dan kelayakan integrasi sesuai §14A. Hitung like yang diterima adapter, sesuai batas pengiriman event platform.

## 7. Zombie, troll dan siklus serangan

Jenis musuh (nama sementara, statistik awal):
- Zombie Cungkring: HP 100, dasar.
- Zombie Bakul: HP 300, pelindung keranjang yang orisinal.
- Zombie Ngacir: HP 200, cepat (kecepatan 3× masih usulan).
- Zombie Tameng: HP 800, defensif.
- Zombie Gembul: HP 2.000, fokus menghancurkan tembok.
- Giant Troll Grumblok: HP dinamis (usulan base 1.500 untuk komunitas kecil, lihat §8); kuat, besar, gerakan komedi.
- Varian lapis baja dan udara dapat hadir pada level tinggi, dengan counter gratis yang jelas.

Contoh jadwal satu siklus: menit 0–3 fase normal; menit 3 serangan kecil; menit 5 wave; menit 10 serangan besar; menit 15 Giant Troll; menit 20 fase pemulihan (jika tidak kalah); menit 30 Super Boss. Ini hanya rancangan awal, bukan aturan waktu yang mutlak. Gunakan timer fase dan wave; waktu boss ditunda bila wave sebelumnya belum selesai, sedang evakuasi, atau game di-pause.

Kemenangan boss menghasilkan perayaan, XP, bahan bangunan virtual, serta kemajuan komunitas. Tidak ada hadiah uang, taruhan, atau undian berdasarkan gift.

## 7A. HP tembok dan pemulihan otomatis (v0.4)

Disepakati: tembok memiliki HP dan pulih sendiri secara bertahap. Semua angka di bagian ini usulan awal dan belum diuji.

- **HP awal:** 1.000 pada level 1. Kenaikan HP per level kampung belum ditentukan.
- **Pemulihan:** setelah 5 detik tanpa terkena serangan, tembok pulih 1% HP maksimum per detik sampai penuh. Dari hampir habis hingga penuh perlu sekitar 100 detik. Serangan baru menghentikan pemulihan dan mengulang hitungan 5 detik.
- **Batas pemulihan:** pemulihan gratis dan tidak bergantung pada like atau gift. Saat HP mencapai 0, kampung masuk COLLAPSED dan pemulihan berhenti. Tembok baru dari REBUILD mulai dengan HP penuh.
- **Tampilan:** bar HP di HUD, retakan bertahap, dan animasi perbaikan kecil ketika pulih.

| Musuh | Damage ke tembok per detik (usulan) |
|---|---:|
| Cungkring | 2 |
| Bakul | 3 |
| Ngacir | 3 |
| Tameng | 4 |
| Gembul | 12 |
| Giant Troll Grumblok | 20 |

Usulan hantaman troll: setiap 3 detik, setelah aba-aba 0,9 detik, semua prajurit dalam jangkauan kehilangan 20 HP dan tembok kehilangan 60 HP.

Contoh hitungan: 10 Cungkring yang semuanya menyerang tembok tanpa perlawanan memberi 20 damage per detik, sehingga tembok level 1 runtuh dalam 50 detik. Damage musuh ke prajurit masih terbuka.

**Layanan warung (usulan):** nama penonton tampil di daftar antrean paling lambat 3 detik setelah event diterima game. Warung melayani 5 pelanggan sekaligus setiap 5 detik, sehingga pelanggan ke-100 selesai dilayani sekitar 100 detik jika tempat prajurit masih tersedia. Batas unit §20 tetap berlaku.

## 8. Dynamic Difficulty Scaling (DDS) — balancing v0.2

Pertahankan risiko runtuh ketika pertahanan aktual kalah. Tingkatkan ancaman setelah performa yang baik, bukan setelah nominal gift tinggi. No engagement timer yang menghukum ketiadaan gift.

**Baseline wave v0.2 untuk review:** Zombie Cungkring HP 100 tidak diubah; zombie kuat memiliki HP 200/300/800/2000 seperti §7. Tambah komposisi musuh dan threat budget, bukan menaikkan HP Cungkring. Contoh: Lv1 10 Cungkring (1000 total HP); level 2 12 Cungkring + 2 Bakul (1800 HP); level 3 12 Cungkring + 3 Bakul + 2 Ngacir (2500 HP). HP hanyalah salah satu biaya threat karena kecepatan, damage wall dan armor juga penting. Jangan mengimplementasikan HP scaling lama sebagai aturan final.

- Hitung sustained DPS dari unit aktif, damage/hit dan interval, kontribusi kakek aktual per interval, dan hit probability; effective defense HP/wall, target accessibility, waktu berjalan, kemampuan musuh. Gunakan rolling average dari 2–3 wave supaya tidak bereaksi terhadap satu spike. Jangan menambahkan nominal gift sebagai parameter.
- Wave director snapshot komposisi saat wave mulai. Tentukan budget dari level dan multiplier. Wave berikutnya: menang <40% time budget dan kerusakan <10%: +20%; menang <70% dan kerusakan <30%: +10%; menang susah: tetap. Bila hancur, level 1 dan multiplier awal. Angka heuristik, bukan hasil playtest.
- **Penonton berkurang (v0.4, disepakati):** multiplier tidak diturunkan ketika penonton pergi. Pertahanan boleh kalah, lalu siklus §9 berjalan: tukang bakso bersembunyi sampai tidak ada zombie, kemudian membangun kembali dari level 1 dengan multiplier awal. Keruntuhan adalah mekanisme penurunan kesulitan. Narasi tidak boleh menyalahkan penonton atau meminta gift.
- Target waktu boss 60–90 detik saat build awal; usulan boss base HP 1500 untuk komunitas kecil (gantikan 10.000 fixed di v0.1), naik bertahap dengan effective DPS. Contoh HP 4500 untuk sustainable DPS 60 × 75 s; 9000 untuk DPS 120 × 75 s, sebelum penyesuaian arena dan fase. Terapkan floor level dan batas pertumbuhan antarwave. Jangan menyimpulkan kemenangan dari DPS saja.
- Boss telegraph serangan, fase shield/break, summon lucu, recovery dan counter gratis. Berikan NPC dasar/tembok yang sanggup menghadapi wave awal dan XP gratis, tanpa menjamin kemenangan otomatis. Jangan membuat game mustahil saat tanpa gift.
- Simulasi headless: 0 viewer, 5/20/100 gratis, mix tier, 10000 like burst, 100000 like burst; cek time-to-clear, wall loss, DPS, resource carryover dan FPS. Buat target setelah data uji. Batasi entitas terlihat menggunakan pooling; jangan mengubah hasil tempur karena rendering LOD.

Rasio combat tabel §5 sudah konsisten; belum ada hasil simulator combat aktual dan angka tetap hipotesis.


## 9. Village Destruction & Rebirth System

Siklus kegagalan merupakan cerita, bukan layar Game Over permanen.

1. **NORMAL:** warung berjualan, pelanggan datang, tentara bertempur.
2. **UNDER_ATTACK:** zombie menyerang; tembok dan pasukan mengalami damage.
3. **CRITICAL:** HP tembok/gerbang kritis, mulai animasi evakuasi.
4. **COLLAPSED:** zombie menembus pertahanan dan merusak bangunan; pasukan dapat dikalahkan.
5. **HIDEOUT:** tukang bakso menyelamatkan gerobak ke bunker rahasia. Dua kakek ikut mengungsi. Ketiganya dan gerobak kekal, tidak pernah mati atau dihancurkan.
6. **ALL_CLEAR:** dimulai hanya ketika tidak ada lagi zombie di kampung. Zombie merusak lalu pergi, usulan 30–60 detik setelah kehancuran, sehingga fase ini selalu tercapai tanpa bergantung pada penonton atau gift. Tukang bakso tetap bersembunyi sampai saat itu.
7. **REBUILD:** vendor dan kakek keluar (usulan 10 detik); membangun tembok dasar (usulan 30–60 detik); warung dapat tampil selama rebuild, lalu buka layanan lagi dan mulai pertahanan dari level 1. Progres pembangunan bisa dipercepat oleh aktivitas gratis sesuai balancing.
8. Kembali ke NORMAL. P0 menguji seluruh transisi dalam satu sesi. Pemulihan setelah restart masuk P2.

| Data | Setelah kebangkitan |
|---|---|
| Multiplier kesulitan | Reset ke nilai awal |
| HP tembok | Penuh pada nilai level 1 |
| Level kampung, bangunan, pertahanan | Reset ke dasar |
| Pasukan aktif dan monster | Reset, penonton dapat bergabung kembali |
| XP, pencapaian, histori kunjungan | Tetap tersimpan sesuai kebijakan privasi |
| Rekor kampung/boss/monster, jumlah kebangkitan | Tetap; counter kebangkitan naik |
| Vendor, gerobak dan dua kakek | Tetap ada |
| Event yang masuk saat evakuasi | Aturan antrean/pengakuan jelas, jangan diabaikan diam-diam |

Rekomendasi: tampilkan progres rebirth dan animasi unik, beri kesempatan penonton ikut membangun; jangan meminta gift untuk membuka fase pemulihan. Untuk retensi, buat rekor musim serta rekor sepanjang masa, agar kehancuran bukan kehilangan total. Mutasi ekstra dari gift berakhir ketika kampung runtuh; informasikan efeknya di awal, jangan menjanjikan karakter permanen sebagai imbalan gift.

## 9A. Variasi kebangkitan kampung (ide untuk diskusi)

Kehancuran tetap reset level pertahanan, pasukan aktif dan bangunan. Pemain tidak kehilangan XP/profil. Setiap rebuild membuka skenario lingkungan yang berbeda, bukan mengulangi adegan identik. Pemilihan tema berdasarkan rotasi/seed atau voting gratis, bukan gift.

| Skenario | Perubahan visual | Tantangan unik |
|---|---|---|
| Kampung Sungai | Jembatan dan dua jalur kecil | Perlu penjaga dua sisi; jembatan dapat diperbaiki |
| Kampung Sawah | Sawah, irigasi, pematang | Zombie bergerak melalui jalur sempit; petani bantu supply |
| Kampung Pasar Malam | Lampion, kios, gerobak ramai | Visibilitas, gelombang dari dua gerbang |
| Kampung Bukit | Lereng, tembok bertingkat | Rute lebih panjang, posisi menara berbeda |
| Kampung Hujan | Genangan, atap tenda, gerobak berpayung | Jalur tertentu lambat; kakek pakai jas hujan |
| Kampung Festival | Dekorasi, pawai dan warung baru | Boss unik, tugas komunitas membangun gerbang |

**Warisan komunitas:** rekor tertinggi, patung/mural atau buku sejarah, badge pencapaian, koleksi resep/tema; bersifat kosmetik/pencapaian, tidak menjadikan tiap rebirth secara otomatis lebih kuat. Progress gratis tetap dapat memilih resep terbuka. Setiap chapter mempunyai ancaman, mini-event, dan satu perubahan peta agar pemain baru langsung memahami mekanik. Mulai dua tema saja (Kampung Sawah dan Pasar Malam) setelah vertical slice. Voting hanya opsional; jika tidak ada vote, rotasi otomatis. Tidak ada pembayaran untuk membuka kebangkitan.

**Timeline rebuild usulan:** evakuasi 8–12 s; zombie merusak dan pergi 30–60 s; scene bunker 10–15 s; warga keluar 10 s; pembangunan 30–60 s (warung kembali tampil segera). Durasi lebih cepat daripada usulan v0.1, sekitar 1–2,5 menit; pastikan pemain mendapat aksi/feedback sejak fase rebuild. Waktu final berdasarkan playtest, tidak tergantung gift.

## 10. Retensi jangka panjang dan variasi konten

- Profil: XP, level komunitas, jumlah kunjungan, bakso dimakan, pertempuran dan prestasi.
- Leaderboard gratis: pelanggan setia, kontribusi pertahanan, pembangun, pencapaian. Hindari papan peringkat yang menekan belanja/menonjolkan pengeluaran.
- Perkembangan visual: gerobak → tenda → rumah makan → pusat kuliner → kampung wisata; simpan pencapaian visual historis walaupun pertahanan reset.
- Kejadian komedi opsional: kucing mencuri bakso, pelanggan kepedasan, hujan, gas habis, rombongan wisatawan, pedagang saingan. Jangan memperkenalkan terlalu banyak sebelum permainan inti stabil.
- Misi sesi: bertahan beberapa wave, membangun menara, menutup gerbang, mengalahkan troll bersama, pecahkan rekor. Beri kesempatan komunitas voting di momen yang tidak mengganggu tempur.
- Musim/milestone: peta baru, jenis bakso, karakter, boss, dan tema lingkungan; bukan reset yang memicu belanja.
- Platform generik jangka panjang: event engine dan combat engine dapat dipakai untuk tema tukang sayur, sate, warung sembako atau pemancingan. Jangan memperluas sebelum MVP valid.

## 11. Kamera, HUD dan audiovisual

Layout 1080×1920 (9:16) sebagai target output awal; komponennya disesuaikan safe area TikTok LIVE, diuji pada layar HP.
- Kamera utama isometrik/3D menampilkan warung, antrean, tembok, dan frontline.
- Kamera sinematik: cooking, pelanggan, transformasi, pertempuran, boss, evakuasi/rebirth. Prioritaskan momen penting; jangan pindah terlalu sering ketika duel berlangsung. Kembali ke overview secara otomatis.
- HUD: level kampung, wave, timer boss, HP tembok, jumlah pasukan, jumlah zombie, rekor, status petunjuk komentar dan like singkat. Hindari teks dekoratif dan overlay promosi gift yang mendominasi.
- Username di atas karakter: batasi panjang, filter konten, beri prioritas nama terdekat/saat fokus, hindari ratusan label saling bertumpuk.
- Suara: efek masak, lemparan, mutasi, zombie, perayaan dan ambience kampung yang orisinal atau berlisensi. Volume narator jelas; musik tidak menutupi TTS.

## 12. Narator otomatis (TTS) dan moderasi

Contoh:
- Komentar valid: “Akbar, satu bakso original siap disajikan!”
- Gift: “Terima kasih, Kak Akbar, atas mawar yang dikirim!”
- Mutasi: “Akbar berevolusi menjadi Prajurit Besi!”
- Kakek: “Waduh, sandal Kakek Brontol melayang!”
- Boss: “Giant Troll mendekati kampung! Pasukan bersiap!”
- Rebirth: “Akhirnya zombie pergi. Bakso kembali buka!”

Alur: event masuk → validasi/normalisasi → filter kata, username dan komentar → buat teks template → antrean prioritas → TTS → audio OBS/LIVE Studio. Prioritas: alert gameplay penting, terima kasih gift yang telah terjadi, komentar/peristiwa rutin. Jangan menyiarkan teks mentah tanpa filter; saring ujaran kebencian, seksual, nama ofensif, spam, promosi judi, ancaman, tautan dan data pribadi. Gunakan template untuk perintah, komentar bebas hanya jika lolos moderasi.

Pada traffic tinggi, narator membacakan ringkasan/ucapan kelompok alih-alih semua pesan mentah; tampilkan feedback visual untuk setiap event yang diterima. Batasi per user, antrean, durasi, dan frekuensi; hindari spam. Moderator dapat mute, blokir, menonaktifkan TTS, dan menghapus label. Voice alternatif: Piper lokal atau ElevenLabs (versi/lisensi voice/biaya belum dibandingkan). Jangan meniru suara selebritas/karakter existing tanpa hak.

## 13. Arsitektur teknis yang direkomendasikan

Sesuai pengalaman pengembang (Rust, Kafka, PostgreSQL, Redis, React, Blender):

```mermaid
flowchart TD
    A[TikTok LIVE / connector yang diizinkan] --> B[Event adapter]
    SIM[Simulator event lokal] --> B
    B --> C[Validasi, dedup, moderation, rate limit]
    C --> D[Command queue / game state authority]
    D --> E[Economy, queue, mutation, combat, DDS, rebirth]
    E --> F[WebSocket state snapshots / deltas]
    F --> G[3D renderer]
    E --> H[(PostgreSQL)]
    E --> I[TTS & audio queue]
    I --> J[OBS / TikTok LIVE Studio]
    G --> J
    K[Admin & moderator dashboard] --> D
    K --> I
```

### Pilihan stack
| Komponen | Rekomendasi awal | Pertimbangan |
|---|---|---|
| Game engine/render | Godot 4.x (GDScript; versi stabil dipilih saat implementasi) | Engine desktop 3D, gratis/lisensi MIT; uji renderer dan benchmark ramai |
| Alternatif | Three.js/Unity, hanya untuk evaluasi jika ada blocker | Tidak mengembangkan dua renderer sekaligus |
| Aset | Blender, GLB/glTF | Rig/animasi reusable, LOD, texture atlas |
| Backend | Rust Axum | Authority, event processing, admin API, WebSocket |
| Persistence | PostgreSQL | State snapshot, profil, progres, audit minimum |
| Redis | Opsional | Rate limit/distributed cache bila benar-benar diperlukan |
| Kafka | Belum perlu MVP | Hindari overhead broker; gunakan queue internal bounded dan event ID. Evaluasi bila banyak room/worker |
| TTS | Adapter Piper/ElevenLabs | Provider dapat ditukar; uji kualitas Indonesia, biaya, hak penggunaan |
| Dashboard | React | Admin controls dan simulasi event |
| Broadcast | OBS / TikTok LIVE Studio | Pilih jalur yang tersedia dan sesuai akun |

### TikTok event contract
Buat interface normalisasi untuk chat, gift, like, follow/share (opsional), room status. Bidang minimal: event ID, room/session ID, stable user ID, sanitized display name, timestamp, tipe, delta count, gift ID/tier/status streak jika tersedia. Connector-specific payload tidak boleh menyebar ke game engine.

TikFinity sebelumnya ditemukan mendokumentasikan Event API WebSocket lokal `ws://localhost:21213/` dengan desktop app. Ini adalah kandidat eksperimen, **bukan bukti persetujuan resmi TikTok untuk game ini**. Tidak disarankan melakukan scraping, mengakali autentikasi, atau menggunakan akses tidak sah. Prioritas: simulator lokal → konfirmasi program resmi dan konektor yang diizinkan → uji dengan akun yang memenuhi persyaratan.

### Performa dan reliabilitas
- Game authority tetap konsisten walaupun renderer refresh; fixed timestep (misalnya 10–20 Hz untuk combat, usulan), render independen sesuai kemampuan mesin.
- Pool NPC/proyektil, instancing, texture atlas, LOD, navigation flow field/grid; batasi karakter terlihat, tetapi jangan menghilangkan aksi tanpa feedback. Gunakan antrean luar kampung untuk overload.
- Hindari simulasikan setiap like sebagai objek/proyektil visual saat trafik tinggi. Akumulasi kredit, proses sesuai batas, dan pisahkan efek visual dari kalkulasi yang tervalidasi.
- Deduplikasi event dan gift repeat/streak, idempotency, out-of-order handling, reconnect dengan backoff, bounded queues, snapshot berkala, dan crash recovery. Jangan hitung event yang hilang atau duplikat sebagai aksi valid.
- Jangan biarkan notifikasi lama muncul setelah reconnect sebagai aksi baru tanpa aturan yang jelas.
- Log event minimal, jangan menyimpan komentar mentah tanpa alasan, batasi retensi dan akses; admin dapat memproses penghapusan data pemain.
- Pengawasan manusia: status koneksi, pause, mute TTS, stop hadiah, turunkan jumlah agen, emergency stop, dan status health check.
- Mulai dengan satu instance/room. Uji target FPS 30 stabil pada perangkat siaran, CPU/GPU, memori dan latensi. Target ini usulan, bukan hasil benchmark.

## 13A. Hardware target — Mac mini M6 16 GB / 256 GB

Apple mengonfirmasi model M6 2026 dengan CPU 12-core, GPU 12-core, unified memory 16 GB, SSD 256 GB serta media engine H.264/HEVC. Sumber resmi: https://support.apple.com/en-gb/128108 dan https://www.apple.com/id/mac-mini/specs/. Bandwidth memori berbeda menurut konfigurasi; jangan mengasumsikan angka maksimum untuk semua RAM. OBS mendukung encoding streaming H.264 via VideoToolbox Apple Silicon: https://obsproject.com/kb/hardware-encoding.

**Verdict:** sangat layak sebagai target MVP low-poly 3D real-time dengan renderer sederhana + OBS/tampilan vertikal 1080×1920 30 FPS + backend lokal ringan. Bukan jaminan dapat menjalankan ratusan karakter rigged kompleks, shadow dinamis, AI model lokal besar, Blender rendering dan streaming secara bersamaan. Unified RAM dipakai CPU/GPU; kapasitas 16 GB dan SSD 256 GB adalah keterbatasan utama. Jika belum membeli dan selisih harga masuk akal, 24 GB/512 GB memberi ruang lebih; SSD eksternal untuk asset/library dan log backup, tidak menggantikan RAM. Tidak perlu menunda prototype bila sudah punya MacBook Air M1 16/512; ukur build awal di sana. Jangan mengklaim benchmark M6 game ini telah ada.

**Kendala khusus integrasi:** FAQ LIVE Studio versi 19 Agustus 2026 yang tersedia melalui mirror menyatakan macOS tersedia; verifikasi download resmi dan kelayakan akun di https://www.tiktok.com/studio/download. OBS tersedia macOS dengan encoder hardware, namun stream key/akses siaran diperlukan jika menggunakan OBS. TikFinity Event API membutuhkan desktop app lokal menurut dokumentasinya, dukungan event adapter macOS belum terverifikasi; gunakan simulator lokal dan konfirmasi konektor resmi terlebih dahulu. Bila desktop connector hanya Windows, solusi terpisah pada mesin Windows yang diizinkan dapat meneruskan event normalisasi melalui LAN yang aman; tidak memerlukan game berjalan di Windows, tetapi jangan gunakan konektor tidak sah.

**Target benchmark (bukan prediksi terukur):**
- Tier A: 30 pemain + 30 zombie, 60 unit aktif; target 1080×1920@30 dan stream H.264.
- Tier B: 60+60; Tier C: 100+100. Naik bertahap, bukan menuntut jumlah tak terbatas.
- Lakukan 30 menit per tier, lalu soak test 2–4 jam dan 8 jam sebelum sesi panjang. Catat FPS median/1% low, frame time 33,3 ms, OBS render/encode lag, memory pressure/swap, GPU/CPU, reconnect, RSS dan TTS latency. Target awal ≥30 FPS stabil, OBS missed frames <1% (target internal, bukan standar TikTok), tidak ada memory pressure merah atau pertumbuhan RAM terus-menerus.
- Gunakan real-time low-poly, shared rig/mesh/material, atlas 512/1024, instancing untuk musuh/props, max 1 shadow-casting directional light, baked light, pool projectile, fixed-tick simulation; jumlah avatar berlabel dibatasi sesuai layar; tanpa Blender Cycles selama live. Godot dokumentasi optimasi: https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html. Konsolidasi v0.3: gunakan Godot untuk MVP; benchmark renderer Forward+/Mobile/Compatibility sesuai perangkat dan kualitas. Jangan memasang beberapa engine sekaligus.

## 14. Kepatuhan TikTok dan hak cipta

Riset dalam diskusi sebelumnya (26 Desember 2026) menemukan halaman resmi TikTok Gaming yang menjelaskan LIVE Interactive Games dengan gift-triggered in-game commands seperti item, buff, enemy spawn dan shield. Halaman tersebut membuka jalur pendaftaran/partner, bukan izin otomatis. Program menempatkan pengalaman kreator bermain game sebagai inti; siaran penuh otomatis tanpa pengawasan tidak diasumsikan boleh.

| Fitur / risiko | Mitigasi |
|---|---|
| Gift baiting / pressure | Jangan mengatakan “gift atau kampung hancur”, mengaitkan kegagalan dengan kurangnya nominal gift, atau menekan pengeluaran. Invitasinya informatif dan sukarela. Kemenangan tetap mungkin gratis. |
| Gift buff & efek game | Verifikasi kesesuaian aturan Indonesia/partner sebelum menghidupkan. Sediakan mode visual-only jika belum mendapat kejelasan. Jangan menjual akses/hadiah item yang bisa dicairkan. |
| Like sebagai aksi | Gunakan like organik; tidak ada bot, akun palsu, skema pertukaran like, atau klaim palsu. Mekanisme ini tetap perlu review agar bukan manipulasi engagement. |
| Pemirsa muda | Tidak menargetkan anak untuk memberi gift; TikTok mensyaratkan minimal 18 tahun untuk koin/gift di Indonesia. |
| Kekerasan | Kartun komedi, tanpa darah/mutilasi; periksa klasifikasi usia dan aturan LIVE Gaming. |
| TTS/overlay | Kreator bertanggung jawab atas komentar yang dibacakan atau ditampilkan; filter dan moderator wajib. |
| LIVE otomatis 24/7 | Jangan meluncurkan unattended stream. Host/moderator hadir, interaksi manusia nyata, transparan, jeda/hentikan bila tidak diawasi. Sistem boleh dirancang mampu beroperasi lama, bukan berarti kebijakan mengizinkan streaming tanpa pengawasan. |
| Originalitas | Pencatatan hak aset/voice/music, desain orisinal, tidak menggunakan aset/karakter game atau kartun existente. |
| Risiko akun | Pantau notifikasi dan LIVE Center, hentikan fitur yang diperingatkan dan gunakan proses banding resmi; jangan menghindari pembatasan dengan akun lain. |

### Sumber rujukan riset sebelumnya
- TikTok LIVE Interactive Games — https://cp-game.tiktok.com/interactive-game-registration
- TikTok Community Guidelines — https://www.tiktok.com/community-guidelines/en/
- Arsip independen Community Guidelines (versi efektif 24 September 2026 ditemukan dalam riset; bukan domain resmi): https://github.com/OpenTermsArchive/pga-versions/blob/main/TikTok/Community%20Guidelines.md
- LIVE Monetization Guidelines — https://www.tiktok.com/live/creators/en-US/rules_and_guidance/live_monetization_guidelines
- TikTok Developer Guidelines — https://developers.tiktok.com/docs/en/our-guidelines-developer-guidelines
- TikTok Newsroom tentang LIVE — https://newsroom.tiktok.com/tiktoklive?lang=en-ZA
- TikTok Newsroom tentang deceptive behavior — https://newsroom.tiktok.com/how-tiktok-counters-deceptive-behaviour?lang=en-150
- TikTok Hadiah (ID) — https://support.tiktok.com/id/live-gifts-wallet/gifts/gifts
- TikTok pelanggaran dan banned — https://support.tiktok.com/en/safety-hc/account-and-user-safety/content-violations-and-bans
- TikFinity Event API (pihak ketiga) — https://tikfinity.zerody.one/

**Keterbatasan:** sebagian halaman aturan resmi tidak dapat diakses langsung saat riset sebelumnya, sehingga sebagian dibaca melalui arsip/publikasi terkait. Ketentuan LIVE Monetization lengkap khusus Indonesia, kelayakan akun, izin integrasi serta mapping gift aktual belum terverifikasi. Tidak ada jaminan bebas demonetisasi, pembatasan LIVE, atau banned. Sebelum rilis: verifikasi lagi melalui LIVE Safety Education Center/partner TikTok, dan dokumentasikan keputusan. Ini arahan desain kepatuhan, bukan nasihat hukum atau persetujuan platform.

## 14A. Pendalaman kebijakan dan approval gate (26 Desember 2026)

**Temuan dengan sumber primer:**
1. Program TikTok LIVE Interactive Games secara eksplisit menerima usulan mekanisme gift berupa perintah game, buff, shield, spawn musuh dan item. Namun halaman pendaftaran menyatakan gameplay kreator tetap menjadi inti. Tidak menyatakan semua game eksternal atau semua gift buff otomatis boleh. https://cp-game.tiktok.com/interactive-game-registration
2. Virtual Items Policy ROW, 22 Jan 2026, mencakup Indonesia dan menyatakan item virtual tidak dapat digunakan untuk membeli/mengakses/mengaktifkan barang/jasa pihak ketiga; syarat tambahan program dapat berlaku. Karena itu, gift-to-stat dalam game pihak ketiga berpotensi membutuhkan persetujuan khusus. Reaksi hiburan di dalam siaran lebih konservatif daripada menjual hak/item permanen, tetapi tidak dijamin bebas risiko. https://t.tiktok.com/legal/page/row/virtual-items/en
3. Creator Network Content Monetization Policy mengidentifikasi fake engagement, gift baiting, low quality, inauthentic LIVE dan monetisasi terkait anak sebagai kategori pelanggaran. Sumber ini adalah aturan jaringan kreator; bukan pengganti teks lengkap LMG untuk akun Indonesia. https://lf16-live-backstage.tiktokcdn.com/obj/ies-hotsoon-draft-sg/webcast-union-platform-i18n/3f1a6596-7db7-4b75-82a9-7f36dd9e7563.html?d=1791105066852
4. TikTok sendiri melarang inflasi sinyal engagement palsu dan otomasi penyalahgunaan platform. Mekanisme like yang terlihat asli tidak otomatis sama dengan fake engagement, tetapi kegiatan tap maraton/pressure/insentif tetap perlu konfirmasi. https://newsroom.tiktok.com/how-tiktok-counters-deceptive-behaviour?lang=en-150
5. Contoh fitur resmi LIVE Match memakai gift dan like sebagai skor kompetisi; itu tidak memberikan izin umum untuk semua mekanisme kustom. https://support.tiktok.com/en/live-gifts-wallet/tiktok-live/live-match
6. Developer Guidelines dan FAQ 30 Nov 2026 mewajibkan review untuk aplikasi yang mengakses API/SDK resmi. Tidak ditemukan verifikasi bahwa public developer API memberikan event LIVE lengkap untuk game ini. https://developers.tiktok.com/docs/en/our-guidelines-developer-guidelines dan https://developers.tiktok.com/docs/en/getting-started-faq
7. TikTok Help (Indonesia) menyatakan koin/gift minimal usia 18; tidak menargetkan pemirsa muda. https://support.tiktok.com/id/live-gifts-wallet/gifts/gifts
8. Panduan Komunitas dalam salinan arsip versi September 2026 menyebut creator bertanggung jawab atas tools termasuk pembacaan komentar dan tampilan, kekerasan fiksi grafis, autentisitas dan ineligible FYF. Arsip bukan sumber resmi langsung; verifikasi in-app. https://github.com/OpenTermsArchive/pga-versions/blob/main/TikTok/Community%20Guidelines.md
9. TikTok dapat membatasi LIVE saat review, memberi strike, dan melakukan ban permanen untuk pelanggaran serius/berulang. Gunakan appeal resmi, bukan akun pengganti. https://support.tiktok.com/en/safety-hc/account-and-user-safety/content-violations-and-bans

### Matriks konfigurasi produksi
| Fitur | Mode awal sebelum approval | Mode sesudah konfirmasi spesifik |
|---|---|---|
| Komentar | Avatar dan XP gratis, moderator | Tetap |
| Like | Simulator lokal / mekanisme gratis yang disetujui | Adaptive Throw Power pada event sah |
| Gift | Terima kasih dan adegan apresiasi yang tidak mengunci akses | Buff combat hanya bila game/region/mekanismenya disetujui |
| Zombie/DDS | Seluruh wave wajar, kekalahan karena combat | Tetap, tidak hitung nominal gift |
| Narator | Template terfilter dan host manusia | Tetap |
| Streaming | Sesi terawasi, bukan unattended 24/7 | Sesuai aturan saat itu |

### Pertanyaan untuk partner TikTok/dukungan LIVE (minta jawaban tertulis)
- Apakah pengembang independen Indonesia bisa bergabung program LIVE Interactive Games? Apa syarat akun dan jalur pendaftaran?
- Apakah gift di siaran yang memicu buff sementara dan transformasi avatar publik dengan alternatif gratis diperbolehkan untuk game eksternal ini? Apakah ada batas durasi/nilai, ketentuan khusus mengenai Virtual Items Policy, atau larangan atas perbandingan tier?
- Apakah setiap lima like organik memicu aksi tempur, termasuk batching dan damage reserve, boleh? Adakah ketentuan tap/like goal, live gaming dan keterlibatan host?
- Sumber event LIVE apa yang resmi/sah untuk komentar, like, gift, dan streak? Apakah konektor pihak ketiga yang dipertimbangkan diizinkan?
- Apakah TTS terfilter + host/moderator manusia diterima? Bagaimana standar pengawasan, batas durasi siaran dan persyaratan kehadiran host?
- Apakah animasi zombie komedi tanpa darah dan perlindungan kampung membutuhkan batas usia khusus?
- Apa kewajiban consent/retensi data untuk username dan profil? Apa prosedur bila fitur dibatasi?

Jangan mengirim pendaftaran tanpa persetujuan pengguna. Siapkan demo video 30–60 detik, flow chart, screenshot, mapping event, feature flags, policy checklist, data inventory, moderation playbook. Sebelum publikasi, cek terkini di LIVE Safety Education Center/creator account dan dapatkan kejelasan regional. Jika tidak jelas, nonaktifkan fitur berisiko dan lakukan review. Tidak ada jaminan lolos moderasi atau aman dari banned. Aturan detail LIVE Monetization Guidelines wilayah Indonesia belum dapat dibaca lengkap langsung melalui web saat riset; bukan nasihat hukum.

## 15. Tahapan produksi, prioritas, dan acceptance criteria

| Tahap | Hasil yang diharapkan |
|---|---|
| P0 — Prototype lokal | Gerobak, satu model pelanggan, antrean, makan, satu mutasi, username, zombie dasar, tembok, dua kakek, simulator chat/like/gift, loop kehancuran/rebirth sederhana |
| P1 — Vertical slice | 3 tier mutasi, troll, DDS sederhana, TTS termoderasi, kamera vertikal, UI, dashboard pause, reset, dan toggle gift; profil dasar |
| P2 — Closed test | Optimasi, event dedup/streak/reconnect, persistence, uji load, crash recovery, verifikasi akses TikTok dan kebijakan; pengujian siaran terawasi hanya setelah syarat terpenuhi |
| P3 — Soft launch | Sesi pendek dengan moderator, observasi retensi, balancing, evaluasi keamanan; rollback jika ada masalah |
| P4 — Live operations | Variasi musuh, season, lebih banyak tier, misi, profesi, leaderboard, perluasan peta; operasional panjang dengan pengawasan |

### P0 yang disetujui untuk v0.4

Gunakan Godot 4 dan GDScript. Sediakan tombol simulator lokal untuk komentar, like dan gift sintetis. Tampilkan nama dan teks sintetis yang aman di layar vertikal 9:16. Gunakan beberapa efek suara dasar untuk lemparan dan benturan. Setiap kali aplikasi dibuka, mulai sesi baru dari level 1.

Jalankan tiga gelombang tetap lalu satu gelombang berat untuk menguji keruntuhan. Gunakan satu jenis zombie biasa dan Giant Troll Grumblok. Troll ditambahkan atas masukan playtest Rian pada 27 Desember 2026: satu di gelombang ketiga (medium) dan minimal satu di gelombang berat. Atur komposisi gelombang secara manual agar skenario dapat diulang. Uji kemenangan dengan pasukan gratis serta kekalahan saat pertahanan kewalahan.

**Uji wajib P0**
- Komentar valid menciptakan tepat satu avatar user; duplikat event tidak membuat avatar tambahan.
- Avatar menyelesaikan antrean → makan → mutasi → bertempur dengan nama yang aman.
- 20 like yang benar-benar terhitung menghasilkan 4 kredit/100 damage potensial; pada aliran normal 4 lemparan dasar atau saat burst paket gabungan ekuivalen. Dengan jatah minimal 100, empat hit dasar mengalahkan zombie HP 100; kedua kakek tidak dapat diserang. Uji konservasi damage, sisa like, overkill, reserve, dan replay.
- Simulasi gift memicu mutasi, tidak menurunkan atau menggandakan buff secara keliru; mode virtual/test terpisah, tidak dianggap gift sungguhan.
- Wave kuat dapat merusak tembok dan mengakhiri kampung; vendor/gerobak/kakek selamat; kampung kembali ke level 1 secara otomatis.
- Setelah rebuild dalam sesi yang sama, tembok level 1 penuh dan pelanggan baru dapat bergabung. Tutup dan buka aplikasi untuk memeriksa sesi baru.
- Jalankan dua uji terpisah di §24 untuk tampilan 30 lawan 30 dan lonjakan 100.000 like.

**Ditunda hingga sesudah P0**

- P1 mencakup kesulitan otomatis untuk gelombang berikutnya, TTS dengan moderasi nama dan komentar, kontrol host di dashboard serta audio tempur lengkap.
- P2 mencakup penyimpanan progres lintas sesi, pemulihan setelah crash, pengujian reconnect, beban 10.000 penonton dan kualitas grafis otomatis. Evaluasi kebutuhan backend Rust dan database setelah prototipe lokal.

### P1 di simulator lokal — usulan, menunggu playtest Rian

Dibuat 28 Desember 2026 di `game/`. Angkanya usulan dan bisa diubah di `game/core/config.gd`.

- **Tiga tingkat mutasi.** Prajurit Biasa, Prajurit Besi (30 XP) dan Berserker (80 XP) memakai angka §5. Pemain yang memukul zombie mendapat 10 XP per gelombang, ditambah 10 XP jika menang dan 20 XP jika ikut memukul troll yang kalah. Gift dan like tidak memberi XP. Tingkat tertinggi yang terbuka dipakai otomatis. XP bertahan saat gugur dan saat kampung runtuh, lalu hilang ketika sesi baru dimulai (persistensi masuk P2).
- **Kesulitan otomatis.** Memakai ambang §8 pada rata-rata tiga gelombang terakhir. Yang naik adalah jumlah zombie, jumlah troll dan kerapatan datangnya, paling tinggi 300%. HP tiap musuh tetap. Kesulitan tidak turun saat penonton pergi dan kembali ke 100% setelah kampung runtuh.
- **Bergantian (disetujui Rian 28 Desember 2026).** Saat lapangan penuh dan masih ada yang menunggu, prajurit yang paling lama bertempur istirahat. Penontonnya diberi pemberitahuan dan dapat mengetik "serang" untuk menyerang lagi. Lama bertempur minimal 45 detik masih usulan.
- **Narator.** Kalimat template dan komentar yang lolos saringan dibacakan dengan Fish Audio bila diatur, atau suara Indonesia bawaan sistem. Urutannya peringatan, terima kasih gift, cerita, lalu pesanan dan komentar. Pesanan yang ramai digabung menjadi satu kalimat.
- **Eksperimen kontrol penonton.** Uji tap, kembali ke markas, gift dan Semburan Kuah sesuai §4A sebagai satu paket. Atur agar kontrol simulator mudah memilih dua pemain dan setiap kategori gift.
- **Panel host.** Jendela terpisah berisi stop darurat, jeda, bisu, baca komentar, gift visual atau mati (`GIFT_VISUAL_ONLY` atau `GIFT_OFF`), sesi baru, dan blokir penonton. Peran host tidak berubah.

### P2 bagian pertama di simulator lokal

Progres kini bertahan setelah aplikasi ditutup atau mati mendadak, sesuai tabel §19, menggantikan aturan P0 bahwa setiap aplikasi dibuka selalu mulai dari level 1. Kualitas gambar menyesuaikan FPS tanpa mengubah hasil tempur. Belum dikerjakan: penyimpanan ID event antarsesi, reconnect, dan uji berjalan lama.

Hasil riset sambungan LIVE ada di [docs/research/tiktok-live.md](research/tiktok-live.md).

**Metrik evaluasi (tanpa target angka yang belum terbukti):** waktu sampai pendaftar melihat avatarnya, waktu antre, latensi event, durasi tonton, persentase kembali pada sesi berikutnya, variasi interaksi organik, win/loss rate per level, waktu rebirth, FPS/CPU/GPU/memori, error/reconnect, jumlah event tertahan dan alert moderasi. Evaluasi dukungan gift agregat sebagai data operasional, bukan mengoptimalkan pengeluaran individu.

## 16. Masukan perbaikan utama sebelum menulis banyak kode

1. **Prioritaskan avatar penonton sebagai daya tarik.** Pemain perlu melihat namanya dan memahami konsekuensi interaksi dengan cepat. Berikan feedback instan meski karakter masih mengantre. Jangan biarkan antrean panjang membuat pemain merasa event-nya hilang.
2. **Tentukan identity/upgrade semantics.** Satu avatar aktif per user; aturan komentar berikut, gift saat mati/evakuasi, gift streak serta transisi antar wave harus konsisten.
3. **Pertahankan keadilan dan alternatif gratis.** Jangan menempatkan pembayaran sebagai satu-satunya jalan menghadapi boss. Turunkan disparitas tier, jadikan gift terutama pertunjukan yang menarik, dan uji jalur XP gratis yang nyata.
4. **Lakukan balancing dengan simulasi, bukan tebakan.** Angka HP/Attack dan jadwal sebelumnya hanya baseline; pisahkan effective combat power dari like rate dan nilai gift. Perlakukan boss sebagai battle dengan fase, telegraph, dan counter.
5. **Buat pertempuran terbaca dari layar kecil.** Fokus beberapa kejadian utama, tandai avatar penting dan HP tembok. Batasi visual clutter dan suara berulang.
6. **Pastikan rebirth cepat dan memuaskan.** Kekalahan harus lucu, memberikan resolusi, dan memberi alasan untuk kembali, bukan menghukum waktu penonton atau memaksanya berbelanja.
7. **Gunakan otomatisasi secara bertanggung jawab.** Game autonom dapat berjalan lama, tetapi siaran perlu host/moderasi manusia dan kontrol berhenti. Jangan mendesain untuk menghindari moderasi platform.
8. **Pisahkan simulasi dengan integrasi sungguhan.** Semua event dapat diputar ulang secara lokal; backend/game engine tidak tergantung satu connector.
9. **Simpan data secara minimum.** Tampilkan username publik yang terfilter; jangan simpan PII/komentar mentah tidak perlu. Tetapkan retensi, akses, penghapusan, dan kebijakan privasi sebelum public launch.
10. **Tentukan anggaran.** Hitung biaya produksi aset, CPU/GPU siaran kontinu, TTS, hosting, moderasi, dan maintenance. Jangan menyusun proyeksi pendapatan gift tanpa data aktual.
11. **Bangun small-first.** Tidak perlu Kafka, banyak profesi, puluhan karakter ataupun monetisasi penuh untuk membuktikan MVP menarik.
12. **Buat dokumen aset dan pengujian kepatuhan.** Periksa hak cipta nama/visual, lisensi, kebijakan LIVE terbaru dan akses API sebelum rilis; hindari klaim “pasti aman dari banned”.

## 17. Pertanyaan yang harus dijawab melalui review AI lain

- Apakah loop komentar → makan → mutasi → bertempur → rebirth sudah cukup memikat dalam 10–30 detik pertama?
- Apa mekanisme counter/skill yang membuat pemain gratis tetap relevan pada level tinggi?
- Bagaimana algoritma DDS dan kurva tier yang ideal agar pemain tidak mengalami snowball, grinding, atau kekalahan tanpa jalan keluar?
- Bagaimana menangani like dalam jumlah sangat besar sesuai aturan 5 like/lemparan tanpa antrean tak terbatas?
- Apakah 2 lemparan/detik cukup, atau perlu model batch yang tetap menjaga rasio dan keterbacaan?
- Bagaimana sistem spawn, navmesh/flow field dan combat untuk ratusan agen pada hardware target?
- Godot sudah dipilih untuk MVP. Bagaimana konfigurasi renderer, scene, MultiMesh, animasi, pooling, dan pemisahan simulasi yang paling efektif untuk 9:16 streaming panjang? Berikan benchmark plan.
- Bagaimana mempertahankan rekor, progres sesi, dan profil ketika server crash atau kampung hancur?
- Bagaimana memoderasi TTS dan username pada beban tinggi sambil menjaga respons personal?
- Bagaimana memvalidasi integrasi TikTok dan mekanisme gift secara resmi? Sebutkan ketidakpastian, jangan mengklaim persetujuan.
- Apa fitur yang sebaiknya dihapus/tunda untuk MVP? Apakah profesi tambahan dan warung multiproduk perlu?
- Apa potensi masalah desain jangka panjang yang belum tertangkap (repetisi, latency, fatigue, fairness, moderation, biaya, dan keamanan)?

---

## 18. Character bible — konsep orisinal untuk review visual

Desain berikut adalah brief untuk model 3D; bukan model siap Blender atau nama yang telah lolos pencarian merek. Satu gaya konsisten: bentuk bulat matte, geometri sederhana, warna cerah, siluet kuat, ekspresi komedi. Tidak mengacu pada bentuk karakter existing. Buat turnaround depan/samping/belakang, proporsi, palet, UV dan rig sesuai hasil review. Sebelum publikasi, lakukan pencarian merek/desain dan dokumentasikan asal aset; konsep generatif tidak otomatis menjamin bebas benturan IP.

| ID | Nama | Desain/siluet | Warna kunci | Animasi |
|---|---|---|---|---|
| V01 | Pak Bakso | Usia paruh baya, gesit, pipi bulat, apron dan sendok kuah besar, gerobak kayu aksen teal | teal/krem/coklat | idle, masak, sajikan, dorong gerobak, sembunyi, rebuild |
| V02 | Kakek Brontol | Pendek, gemuk, kumis melengkung, kacamata bulat, sarung | jingga/plum | berpose, mengomel, lempar sandal/gayung, evakuasi |
| V03 | Kakek Jebrag | Tinggi kurus, janggut lancip, ikat kepala, celana longgar | turquoise/kuning/navy | tertawa, lempar baskom, evakuasi |
| V04 | Pelanggan | Avatar dasar bebas gender/variasi pakaian/wajah, mangkuk bakso, nama publik aman | lime/charcoal | jalan, antre, duduk, makan, transform |
| P01 | Prajurit biasa | Kain pelindung, helm bulat, pedang latihan kayu | tan/kayu | serang, blok, kalah kartun |
| P02 | Prajurit besi | Baju besi muted, ikat pinggang, pedang besi | silver/biru | serang, blok |
| P03 | Berserker | Pelindung tebal, kapak mainan besar, tubuh sedikit lebih lebar | coklat/hijau | cleave, stomp |
| P04 | Prajurit api | Armor coral dengan nyala geometris | coral/emas | fire arc, aura |
| P05 | Giant Knight | Bahu bulat besar, palu, badan stout | bronze/oranye | slam area |
| P06 | Dragon Warrior | Helm naga orisinal, tanduk pendek, armor segment | jade/teal/emas | ranged ember |
| P07 | Legendary Titan | Armor kristal, lingkar geometri melayang, tanpa simbol agama | turquoise/emas | petir komedi |
| Z01 | Cungkring | Kepala bentuk pir hijau mint, overall garis jingga, kaki kecil panjang | mint/oranye | limbung, kepulan asap |
| Z02 | Bakul | Bulat ungu, keranjang anyam sebagai helm | ungu/mustard | guard, keranjang lepas |
| Z03 | Ngacir | Kurus, telinga besar, sepatu roda lucu | teal/magenta | skate, tersandung |
| Z04 | Tameng | Gemuk biru, panci warna-warni, papan potong sebagai perisai | biru/merah | tameng, stagger |
| Z05 | Gembul | Bulat jingga, lengan besar, kaki pendek, ekspresi mengantuk | oranye/coklat | pukul tembok, stumble |
| B01 | Giant Troll Grumblok | Batu ungu, lumut bahu, hidung bulat, alis batu, lengan besar | ungu/lumut | reveal, telegraph, slam, kalah komedi |

**V01 — [Pak Bakso Klasik, konsep A](concepts/pak-bakso-a.png)** disetujui Rian untuk P0. Pertahankan peci hitam, kumis tebal, pipi bulat, baju krem, celemek teal, syal oranye dan sendok kuah besar. Gerobak kayu memakai atap pelana teal, lis krem bergelombang bertepi merah, roda teal, etalase kaca dan motif mangkuk ayam jago. Gunakan gambar ini sebagai acuan pemodelan 3D. Konsep dibuat dengan OpenAI ImageGen untuk proyek ini. Status lisensi aset produksi perlu diperiksa saat integrasi.

**V02 dan V03 — [Duo Kakek, konsep A Jawa–Papua](concepts/duo-kakek-a-jawa-papua.png)** disetujui sebagai acuan visual P0. Keduanya sahabat dan tetangga di Kampung Nusantara. Gunakan bentuk bulat, ekspresi wajah dan material matte yang konsisten dengan Pak Bakso Klasik. Pertahankan perbedaan tinggi dan lebar tubuh agar keduanya mudah dikenali di layar vertikal.

- **Brontol (kiri) — Yogyakarta.** Mantan penjaga sekolah yang teliti. Ia menghitung sandal cadangan sebelum bertugas. Siluetnya pendek dan bulat, dengan kumis putih melengkung, kacamata bundar, baju jingga bergaris lurik, sarung kotak-kotak warna plum dan sandal jepit merah. [Rujukan surjan dan lurik Yogyakarta](https://www.indonesia.travel/id/id/travel-ideas/culture/surjan-and-jarik-yogyakarta)
- **Jebrag (kanan) — Jayapura.** Mantan mekanik yang gemar berimprovisasi. Ia menyeimbangkan baskom aluminium di telapak tangan sambil bercanda dengan Brontol. Siluetnya tinggi dan kurus, dengan rambut putih keriting, janggut lancip, ikat kepala kuning, kemeja turquoise, celana longgar navy dan tas noken. [Rujukan noken Papua](https://www.indonesia.travel/id/id/travel-ideas/culture/noken-bag)

Gambar Duo Kakek dibuat dengan OpenAI ImageGen menggunakan konsep Pak Bakso A sebagai acuan gaya. Detail busana dan noken pada gambar adalah interpretasi artistik untuk ditinjau sebelum pemodelan 3D. Sandal dan baskom pada gambar merupakan acuan prop kosmetik sesuai §6.

**Aset visual:** tiga konsep lineup (hero/customer, tujuh mutasi, enam musuh) dibuat sebagai concept art dan disertakan dalam paket review; bukan model rigged, texture sheet, atau aset yang siap pakai. Untuk produksi, gunakan modular rig (pelanggan/prajurit berbagi rig sejauh memungkinkan), model LOD0 dan LOD1, UV atlas, animasi loop dan hit reaction tanpa darah. Buat prop list gerobak, mangkuk, sendok, sandal, gayung, baskom, piring, pagar, gerbang, bunker, serta floating damage text. Semua ilustrasi harus ditinjau konsistensi dan orisinalitasnya.

## 19. Siklus LIVE, persistence, dan gift sementara — keputusan v0.3

**Keputusan pengguna:** animasi spesial untuk pemberi gift tetap dibuat, dan meningkatkan statistik pertempuran ketika mode tersebut diizinkan TikTok. Peningkatan dari gift tidak boleh menjadi hak permanen dan tidak dibawa ke LIVE berikutnya. Ini bukan berarti seluruh game di-reset setiap kali siaran dihentikan.

### Model data dan kondisi akhir

| Data | Stop terencana / LIVE baru | Crash/reconnect dalam sesi LIVE yang sama | Kampung runtuh |
|---|---|---|---|
| Level kampung, bangunan, HP tembok, fase/wave/timer | Simpan, kemudian lanjutkan; waktu offline dibekukan | Pulihkan checkpoint + journal | Reset ke level 1 dan rebuild |
| XP gratis, tier bakso yang dibuka lewat progres gratis, rekor dan prestasi komunitas | Simpan | Pulihkan | Simpan |
| Avatar aktif, HP dan posisi | Simpan state dasar; spawn kembali jika perlu | Pulihkan sesuai state authority | Reset; dapat bergabung lagi |
| Tier/buff khusus gift dan statistik tambahannya | Hapus saat sesi berakhir; jangan dipulihkan di sesi baru | Boleh dipulihkan hanya jika identitas sesi masih valid dan mekanisme memang diizinkan; jika ragu hapus buff | Hapus |
| Bukti event gift dan idempotency key | Retensi minimum untuk dedup/audit, bukan entitlement | Cegah double apply | Retensi minimum; bukan entitlement |
| Event/like reserve yang sah | Simpan sesuai aturan komunitas yang diumumkan, bukan hak gift | Replay idempotent | Konversi bagian reserve sesuai aturan rebuild §6 |

Contoh: Akbar memiliki tier natural 2 melalui XP gratis, mendapat gift besar (misalnya Orca, nilai/katalog aktual belum divalidasi), mengalami animasi mutasi tier 7 dalam sesi yang sedang berlangsung jika mode approved aktif. Saat LIVE baru, tier natural kembali 2, bukan 7 dan bukan reset seluruh XP ke nol. Tier awal bebas dipilih berdasarkan unlock gratis. Awal sesi menampilkan status yang jelas. Tidak ada janji bahwa nominal tertentu selalu memberikan tier tertentu, terutama sebelum mapping dan approval resmi.

Rumus usulan: effective_tier = max(free_unlocked_tier, active_session_gift_tier). Terapkan ke HP, damage, skill dan animasi sesuai tier. Saat buff dicabut, hitung HP ulang dengan aturan konsisten yang tidak menciptakan full heal/eskalasi HP; usulan clamp current HP terhadap max HP dasar. Jangan memindahkan gift boost ke permanent XP, inventori, kredit redeemable, atau entitlement offline. Apabila karakter gugur sebelum LIVE selesai, aturan apakah buff masih aktif sampai respawn belum final; rekomendasi konservatif: berakhir ketika gugur, kecuali ada keputusan dan approval lain. Jika ada gift pada saat evakuasi, apresiasi visual segera; jangan menjanjikan buff melewati batas sesi atau collapse.

### Session lifecycle dan recovery

- Session manager menggunakan session_id LIVE yang stabil, bukan sekadar proses komputer. State ACTIVE → DRAINING → HIBERNATED → RESUMING. Session baru memiliki namespace buff kosong. Tombol stop LIVE mengakhiri buff, menyelesaikan event yang sudah diakui, commit checkpoint atomic dan menutup koneksi.
- Authority menyimpan checkpoint setiap 5–10 detik (usulan), write-ahead event/transaction untuk perubahan penting, sequence dan dedup. Checkpoint memuat skema versi dan last processed sequence. Progres natural dan overlay sesi dipisahkan secara eksplisit.
- Tidak ada simulasi zombie terus berjalan saat offline; damage dan timer dibekukan. Recovery setelah crash memverifikasi status LIVE. Jika koneksi putus, tahan aksi baru atau mode aman; replay hanya event yang sah dan belum diproses.
- Jangan merancang unattended 24/7. Tidak ditemukan konfirmasi batas durasi maksimum universal atau izin 24/7 untuk akun Indonesia dalam diskusi sebelumnya. Gunakan jadwal sesi terawasi, misalnya beberapa jam per sesi berdasarkan kelayakan akun, dengan host/moderator dan tombol stop. Uji daya tahan aplikasi secara lokal 8–24 jam tidak berarti LIVE tanpa pengawasan diperbolehkan.
- Mode produksi default tetap GIFT_VISUAL_ONLY atau GIFT_OFF sampai persetujuan spesifik atas GIFT_COMBAT_APPROVED. Non-persistence mengurangi risiko janji hak permanen tetapi bukan otomatis kepatuhan; tidak ada jaminan bebas sanksi. Lihat §14A dan Virtual Items Policy ROW: https://t.tiktok.com/legal/page/row/virtual-items/en.

## 20. Audience surge, rate limiter dan crowd simulation

**Keputusan:** fase awal menggunakan rate limiter dan batas entitas agar mesin tidak crash walaupun viewer melonjak. Jumlah penonton bukan jumlah karakter fisik di layar. 10.000 orang menonton tanpa komentar tidak menimbulkan 10.000 avatar; 10.000 user yang masing-masing mengirim komentar valid dapat memiliki hingga 10.000 identitas/logical records dan antrean, bukan 10.000 model rigged aktif sekaligus.

### MVP initial guardrails (usulan, bukan hasil benchmark)

| Batas | Nilai awal |
|---|---:|
| Target video | 1080×1920, 30 FPS |
| Pelanggan fisik di antrean | 30 |
| Prajurit fisik aktif | 100 |
| Zombie fisik aktif | 100 |
| Total unit visual aktif gabungan | 200 maksimum awal; benchmark mulai 100 |
| Spawn/render baru | maksimal 5/detik |
| Lemparan kakek | maksimal 2/detik gabungan |
| Tick simulasi otoritatif | 10–20 Hz (uji) |
| Comment command per user | satu avatar aktif; cooldown konfigurabel, usulan 10–30 detik |
| TTS | 1 voice aktif, antrean terbatas, ringkasan saat surge |

Batas per jenis bukan jaminan semuanya aktif bersamaan; global cap selalu berlaku. Prioritaskan unit dalam pertempuran, hero dan vendor, lalu pelanggan. Gunakan pooling, MultiMesh untuk unit/prop yang cocok, shared meshes/material, LOD, impostor/crowd backdrop, collision layers, navigation grid/flow field dan culling. Nama unit dimunculkan saat fokus, bukan ribuan label bersamaan.

### Alur event dan perlakuan adil

1. Terima event dari sumber sah, normalisasi, moderasi, dedup event ID/streak/delta. Pisahkan input event dari spawn frame. Akui event valid melalui feedback singkat/counter; konfirmasi antrean hanya jika diterima secara nyata.
2. Satu pelanggan logis per user; komentar berikutnya mengubah command atau antre ulang jika valid. Pending join memakai FIFO per user dengan rotating groups dan bounded queue; no spam advantage. Pelanggan bisa melihat posisi antrean atau estimasi yang jujur; tampilkan nama ketika benar-benar diwakili. Jika penuh, tampilkan status kapasitas dan cara bergabung lagi secara gratis, bukan berpura-pura sudah masuk.
3. Pisahkan logical simulation dari render. Dalam MVP, status antrean nonaktif bukan unit yang sudah bertempur. Pada tahap lanjut battalion/kelompok logis dapat disimulasikan dengan himpunan anggota dan unit representatif; jaga scoring dan keterbacaan. Jangan memberikan damage pada unit yang tidak berhak hanya karena viewer bertambah.
4. Like sah diakumulasi sesuai §6; jangan buat objek per like. Burst meningkatkan daya per lemparan dengan clamp dan reserve; tetap 5 like = 25 potential damage; popup actual hit, bukan potential fiktif.
5. Gift diterima dan dicatat idempotent sesuai aturan platform; jangan diam-diam menghilangkan event yang telah diakui. Efek visual diapresiasi dalam feed/event ringkas jika backlog tinggi; replay/expired session harus transparan dan tidak menciptakan buff persisten. Gunakan antrean in-memory terbatas dengan persistent journal untuk event penting yang sudah diterima. Tidak menjanjikan event yang tidak sampai dari platform.
6. Admin melihat event/sec, backlog size, oldest event age, rejection/drop by type, spawn/sec, accepted/replayed, TTS lag dan health. Rate limiter harus bisa diubah tanpa rebuild. Jangan melakukan blocking I/O di main render thread.

### Adaptive quality (ambang awal usulan)

| Kondisi terukur | Respons |
|---|---|
| 30 FPS stabil + memori aman | Normal; cap awal, 5 spawn/detik |
| 25–29 FPS atau frame time memburuk | Kurangi partikel, bayangan, label dan LOD; tidak mengurangi damage valid |
| 20–24 FPS / tekanan memori meningkat | Kurangi spawn (misalnya 2/detik), pause cosmetic events, sederhanakan crowd |
| Di bawah 20 FPS sustained / memory pressure kritis | Stop spawn baru sementara; terus akui/antre input yang dapat ditangani; fallback scene dan emergency pause bila state terancam |
| Pulih stabil | Naikkan kualitas/spawn perlahan dengan hysteresis (misalnya 30 s stabil) |

Gunakan rolling frame-time, GPU/CPU, RAM/swap, queue lag, OBS rendering/encoding lag; hindari switching setiap frame. Render LOD tidak mengubah hasil combat. Jika authority juga overload, lakukan backpressure dan controlled pause alih-alih mengurangi damage secara diam-diam. Tes sintetis terpisah: idle, 100/1.000/10.000 identitas, 1.000 event/detik burst, 100.000 like burst, 100–200 unit visual, crash/reconnect dan 8 jam soak. Semua adalah target stress test usulan, bukan kapasitas terbukti. Ukur acceptance serta waktu sampai nama tampil, event yang diproses/gagal, p95 latency, queue drain, 1% low FPS, OBS drops, memory growth dan invariants.

Fase lanjutan: perkembangan warung berdasarkan kapasitas komunitas (gerobak 1–20; warung 21–100; rumah makan 101–500; produksi 501–2.000; pusat kuliner/pabrik 2.001–10.000 logical participant, usulan). Ini bukan komitmen tampilan semua unit, dan bukan fitur wajib MVP. Beri indikator progres serta perayaan untuk setiap batch yang selesai.

## 21. Enam alternatif gaya visual (review, belum dipilih final)

| Opsi | Arah | Kekuatan | Risiko/biaya |
|---|---|---|---|
| A | Stylized cartoon tower defense 3D | Ekspresif, siluet kuat, nyaman layar HP | Perlu model/rig dan animasi konsisten |
| B | Faceted low-poly 3D | Geometri hemat, warna kuat, cepat diproduksi | Ekspresi perlu perhatian |
| C | Voxel/block 3D | Modular, mudah dibangun ulang kampung | Bentuk bisa terasa kaku |
| D | Clay miniature | Permukaan matte lembut, diorama khas | Shader/lighting dan detail dapat membebani |
| E | Hand-painted fantasy 3D | Atmosfer dan tekstur kaya | Waktu tekstur, konsistensi asset |
| F | Chibi toy 3D | Figur koleksi lucu, mudah dikenali | Waspadai desain yang terlalu mirip IP lain |

Rekomendasi AI untuk diskusi: gabungkan A+B, cartoon ekspresif dengan mesh low-poly teroptimasi; tidak dianggap persetujuan final pengguna. Buat vertical slice karakter yang sama di dua gaya dahulu (vendor, duo kakek, prajurit, Cungkring, troll, satu jalur kampung). Bandingkan visual pada 9:16, keterbacaan username, silhouette, animasi, triangle count, draw calls, frame time dan biaya produksi. Jangan gunakan karakter, UI, level, musik, atau aset dari Plants vs. Zombies, Upin & Ipin atau game/kartun lainnya. Referensi hanya genre dan prinsip keterbacaan.

Konsep visual yang sebelumnya dibuat (terpisah di Library, belum berupa model 3D produksi):
- Bakso Mutant dalam tiga gaya.png
- Bakso Mutant: Tiga Gaya Pertahanan Desa.png
- Jajaran Tujuh Pahlawan Bakso.png
- Empat Karakter Gerobak Bakso Desa.png
- Deretan Monster Kocak Penjaga Desa.png

## 22. Audio combat, spatial feedback dan TTS

- Bedakan anticipation/swing (serangan dimulai), projectile travel, impact (hit benar-benar terkonfirmasi authority), block/miss, down/death kartun. Jangan mainkan impact kalau serangan gagal.
- Pedang: swoosh dan clang; kapak: whoosh berat dan thud; api: whoomp/crackle singkat; palu: stomp/rumble; naga: ember; titan: zap; kakek: flap sandal, plastik gayung, clink sendok/piring, dent baskom. Zombie komedi menggumam, tersandung atau pop; boss telegraph khas sebelum slam; vendor memasak, mangkuk dan sendok, ambience kampung.
- Setiap weapon/impact punya 3–5 variasi original/berlisensi dan pitch/gain kecil agar tidak monoton. Audio event memuat event_id, server tick, material, target, actual_damage, priority, position. Sinkronkan animasi hit/impact/damage number dengan event yang sama. Damage text menunjukkan nilai aktual setelah mitigation/overkill; paket kakek tunjukkan xN sebagai charge terpisah. Gunakan pooling serta aggregate popup pada crowd. Miss/block dapat memakai label singkat.
- Godot AudioStreamPlayer/AudioStreamPlayer3D dan audio buses: SFX, Ambience, Music (jika ada), Voice/TTS, UI. Limiter master untuk mencegah clipping; duck SFX/musik saat TTS, jangan hilangkan telegraph boss. Musik hanya original/berlisensi dengan cakupan live dan komersial; jangan meniru soundtrack existing.
- Budget polyphony awal (konfigurabel): prajurit 12, zombie 6, kakek 2, boss/spesial 4, ambience 4, TTS 1 = 29 voice bersamaan; musik terpisah jika ada. Prioritas boss, TTS, transformasi, impact yang dekat/fokus; agregasi banyak hit dalam window 100–250 ms (usulan). Voice limit bukan batas jumlah aksi combat.
- Pada trafik normal, komentar valid mendapat template personal dan pemberi gift ucapan terima kasih yang netral; pada surge, ringkas grup, tampilkan feed username aman, hindari membacakan duplikat, jangan mengulang nominal atau membujuk gift. Batasi per user/jenis, TTS timeout, queue age, mute moderator dan fallback text. TTS lokal (mis. Piper dengan voice berlisensi) atau ElevenLabs sebagai opsi setelah uji biaya, latensi dan lisensi suara Indonesia. Jangan meniru karakter/figur publik. Jangan membacakan PII, komentar ofensif, atau link.

## 23. Godot dan rencana scaling hardware

### Engine MVP dan arsitektur

Godot gratis dan open-source dengan lisensi MIT; tidak ada royalty engine untuk penggunaan komersial. Sertakan notice lisensi yang diperlukan saat mendistribusikan game; plugin, model, audio dan font memiliki lisensinya sendiri. Sumber: https://godotengine.org/license/. Gunakan Godot + Blender (glTF/GLB) + Rust Axum bila backend diperlukan + PostgreSQL + WebSocket + OBS. Renderer membaca snapshot/delta authority; simulasikan event dengan adapter lokal sebelum integrasi LIVE yang disetujui. Redis/Kafka tidak wajib MVP. Jangan menjalankan Blender render produksi berat bersama siaran pada mesin 16 GB.

### Pilihan perangkat berdasarkan diskusi terakhir (bukan hasil benchmark game)

| Perangkat | CPU / GPU | Unified RAM / SSD | Implikasi |
|---|---|---|---|
| Mac mini M6 basic (satu unit) | 12 / 12 core | 16 / 256 GB | Mulai satu mesin; media engine hardware untuk streaming |
| Dua Mac mini M6 basic | 24 CPU core agregat; 12 GPU per mesin | 16 GB per mesin, bukan satu RAM 32 GB | Pisahkan backend/TTS/DB/simulator dari renderer; GPU tidak otomatis digabung |
| Mac Studio M5 Max basic | 18 / 32 core | 36 / 512 GB | Lebih banyak GPU/RAM pada satu renderer; dua video encode engine menurut spesifikasi yang dirujuk sebelumnya |

Spesifikasi merujuk diskusi sebelumnya: https://www.apple.com/id/mac-mini/specs/ dan https://www.apple.com/id/mac-studio/specs/. Verifikasi konfigurasi/harga aktual sebelum membeli. Tidak ada pengukuran FPS aktual Bakso Mutant pada perangkat ini dan jumlah viewer tidak menjamin kebutuhan kapasitas tertentu.

### Strategi scaling dan diagnosis

1. **MVP:** gunakan satu Mini M6 16/256 jika sudah dibeli, atau mulai prototype di MacBook Air M1 16/512 / Lenovo Legion yang sudah ada. Benchmark dengan OBS encoding hardware, visual sederhana dan simulator lokal. Gunakan SSD eksternal untuk aset/log backup bila dibutuhkan, bukan pengganti RAM.
2. **CPU/event bottleneck:** gunakan homelab Ubuntu yang sudah ada jika mampu, atau second mini sebagai worker. Pisahkan event adapter, normalisasi, PostgreSQL, authority backend dan/atau TTS melalui LAN. Uji CPU/mem/latensi homelab; jangan mengasumsikan cukup. Renderer+OBS tetap satu mesin. Gunakan connection authentication, heartbeat, reconnect, snapshots, schema versioning, backpressure; satu authority untuk mencegah split brain.
3. **GPU/RAM renderer bottleneck:** jika optimasi Godot dan offload tidak memperbaiki FPS/memory pressure, upgrade ke Mac Studio M5 Max; pemodelan/rendering adegan yang sama tidak otomatis memakai dua GPU mini. Gunakan Mini lama untuk backend/DB/TTS/simulator atau pekerjaan lain, bukan membuang investasi.
4. **Jika masalahnya encoder/network/connector:** ukur OBS dropped frames (render vs encoding vs network), latency LAN/upstream, dan event adapter reconnect terlebih dahulu. CPU/GPU upgrade tidak memperbaiki semua gangguan jaringan atau kebijakan API.
5. **Decision gates:** 30 FPS stabil (frame budget 33,3 ms), 1% low, p95 frame time, OBS lag/drop (target internal <1%), no sustained red memory pressure/swap growth, ingest throughput/oldest queue age, p95 event-to-feedback, TTS queue, log disk growth. Uji 30 menit per load tier, kemudian 2–4 jam dan 8 jam soak; catat konfigurasi, assets, kamera, jumlah unit, bitrate/output; ulangi setelah offload sebelum memutuskan pembelian.

Skala horizontal untuk pekerjaan terpisah; skala vertikal untuk bottleneck satu renderer. Tidak ada rencana membeli dua mini secara otomatis ketika viewer mencapai 10.000. Semua threshold harus divalidasi dengan prototype; keputusan pembelian tetap pengguna.

## 24. Kriteria penerimaan dan keputusan terbuka

### P0 — simulator lokal v0.4

- [ ] Godot scene P0 berjalan dengan event simulator; build di hardware yang tersedia, tanpa TikTok LIVE sebenar.
- [ ] **Uji tampilan dan performa.** Jalankan 30 prajurit melawan 30 zombie bersamaan di 9:16. Catat FPS dan periksa keterbacaan nama, HP tembok, antrean dan angka damage.
- [ ] **Uji hitungan like.** Kirim 100.000 like sintetis sebagai satu event pada gelombang dengan total HP 1.000, tanpa cadangan awal. Dengan batas 15%, pastikan damage aktual ≤150, total tiap lemparan ≤50 termasuk splash, dan laju gabungan ≤2 lemparan/detik. Jika 150 diterapkan, cadangan sebelum konversi harus 499.850 dari 500.000 poin potensial. Ulangi ID event yang sama dan pastikan saldo tidak bertambah.
- [ ] **Uji perisai personal di simulator.** Dua prajurit dari ID berbeda mulai di 0/20. Untuk pemain A, kirim 19 like lalu kirim ulang ID event yang sama. Pada like ke-20 yang unik, hanya A mendapat perisai. Ukur perlindungan 3 detik dan cooldown 30 detik dari aktivasi. Pastikan damage kembali setelah perisai habis. Uji batch lebih besar dari 20, like saat cooldown, kematian dan pemesanan ulang avatar, serta reset sesi dan keruntuhan. Pastikan saldo komunitas mengikuti setiap like sah sekali dan HUD menunjukkan progres, perisai dan cooldown.
- [ ] Uji lemparan parsial §6 dengan jatah 10 dan cadangan 25. Cocokkan angka di layar dengan damage aktual dan saldo.
- [ ] Tembok pulih bertahap hanya setelah 5 detik tanpa serangan, berhenti saat diserang, dan tidak pulih setelah runtuh.
- [ ] Simulasi penonton turun dari 100 ke 0: kampung dapat runtuh, tukang bakso menunggu sampai tidak ada zombie, lalu permainan kembali ke level 1 tanpa bantuan operator.

### Eksperimen tap, gift dan ulti di simulator

- [ ] Pakai pemain A dan B. Hanya A yang tap atau mengetik `serang`. Ukur jendela serang 8 detik, verifikasi B tetap di markas, lalu tukar peran. Uji tap yang menyegarkan timer, event duplikat, batch like, dan jeda host.
- [ ] Biarkan timer habis dan periksa bahwa avatar berhenti menyerang. Coba input saat ia masih pulang dan setelah ia tiba. Periksa ID, HP, tingkat dan giliran masuk saat lapangan penuh.
- [ ] Uji gift di bawah Donat, Donat dan di atas Donat dengan durasi 10, 20 dan 30 detik tanpa tap. Periksa bahwa Donat dan gift di atasnya menembakkan satu Semburan Kuah. Uji gift ganda, combo, gift beruntun, pertemuan dengan Grumblok dan reset.
- [ ] Mainkan gelombang dengan dua pemain aktif tanpa gift, lalu ulangi dengan gift sintetis. Catat kontribusi tempur masing-masing, hasil gelombang dan keterbacaan konfirmasi di 9:16. Jalankan suite lengkap, sertakan hasil simulator dan commit akhir untuk satu review.

### Setelah P0

- [ ] Burst 10.000 identitas logis dan 1.000 event/s diuji sintetis; bounded queue tidak OOM; global visual cap ditaati, feedback/rejection transparan; no duplicate avatar atau gift.
- [ ] 20 like sah memberi 100 damage potensial; surge tidak mempercepat animasi melampaui 2 lemparan/detik total; reserve/repair tercatat dan actual damage popup akurat.
- [ ] Sound swing/hit/miss dan TTS dimoderasi, tidak clipping; polyphony dan latency terbatas saat crowd besar.
- [ ] Stop LIVE terencana: state kampung/progres gratis dilanjutkan, buff gift tidak hadir pada LIVE berikutnya; crash dalam sesi yang sama tidak menggandakan event. Collapse mereset level dan buff gift.
- [ ] Visual style A/B dibandingkan dari gameplay 9:16; final choice dan karakter orisinal direview.
- [ ] Telemetry mendukung diagnosis bottleneck sebelum pembelian mesin tambahan.
- [ ] Verifikasi resmi izin akses event, gift-to-combat, like-to-damage, TTS, jadwal LIVE serta moderasi sebelum aktivasi publik. Mode risiko rendah tetap default.
- [ ] Putuskan batas buff apabila gugur, aturan refresh/upgrade dari gift berulang, konversi cadangan like untuk perbaikan, cooldown command, retensi data, aturan boss serta spawn admission. Angka awal semua dapat dituning dan bukan hasil uji.

### Keputusan terbuka dan peran host
- [ ] Putuskan damage musuh ke prajurit, kenaikan HP tembok per level, dan kecepatan layanan warung. Uji angka §7A dan ukur dampak batas Duo Kakek serta perisai personal terhadap performa pasukan dan HP tembok.
- Peran host tidak diubah untuk sementara, sesuai arahan pengguna 27 Desember 2026.

## Kesimpulan

Bakso Mutant memiliki mekanisme pembeda: karakter komunitas yang lahir melalui aktivitas penonton, mutasi melalui bakso, Duo Kakek sebagai pertahanan kolektif, DDS, serta kehancuran dan kebangkitan kampung. Sasaran utamanya adalah membangun pengalaman interaktif yang fun, cepat terbaca, bertahan lintas sesi, orisinal, dan layak dijalankan secara bertanggung jawab.

**Langkah berikut** — Bangun prototipe lokal sesuai §15 dan jalankan uji P0 di §24. Catat hasil playtest sebelum menetapkan angka balancing.
