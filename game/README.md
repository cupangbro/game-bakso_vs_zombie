# Prototipe P1

Prototipe lokal Bakso Mutant sesuai GDD §15 dan §24. Dibuat dengan Godot 4.5 dan diuji di 4.8 dengan GDScript, memakai event sintetis tanpa koneksi TikTok.

## Menjalankan

1. Pasang Godot 4.5 atau lebih baru, misalnya `brew install --cask godot` di Mac.
2. Buka Godot, pilih **Import**, lalu pilih `game/project.godot`.
3. Tekan F5. Atau dari terminal di folder utama repo: `godot --path game`

Klik "+10 penonton" dan "100 like", lalu tunggu zombie datang. Tombol "Penonton otomatis" menjalankan komentar dan like tiruan terus-menerus.

| Tombol | Fungsi |
|---|---|
| F1 | Sembunyikan atau tampilkan panel simulator |
| F2 | Tampilkan FPS |
| F3 | Tampilkan atau sembunyikan panel host |
| Spasi | Jeda |

## Panel host dan narator

Panel host terbuka di jendela sendiri. Di OBS, tangkap hanya jendela permainan supaya panel ini tidak tersiar.

- **Stop darurat** menutup layar permainan, membungkam narator, dan menolak semua event sampai dilanjutkan.
- **Sesi baru** harus ditekan dua kali. Daftar blokir, pilihan gift, dan tingkat penonton tetap berlaku.
- **Blokir** mengeluarkan penonton dari antrean dan mengganti nama prajuritnya. Prajurit itu tetap bertempur sampai gugur.

Narator memakai Fish Audio bila sudah diatur, dan suara Indonesia bawaan sistem sebagai cadangan. Tanpa keduanya, kalimat hanya tampil di panel host. Suara bawaan keluar lewat audio sistem, jadi OBS harus menangkap audio desktop.

Untuk Fish Audio, isi kunci API dan tautan suara di panel host, tekan **Simpan suara**, lalu **Coba suara**. Kunci disimpan di `narator.cfg` dalam folder data aplikasi (di Mac: `~/Library/Application Support/BaksoMutant/`), bukan di repo. Berkas itu tidak terenkripsi. Kalimat narator, termasuk nama dan komentar yang lolos saringan, dikirim ke Fish Audio. Bawaannya model gratis `s3-pro-free` untuk uji coba; untuk siaran, ganti `model` di berkas itu menjadi `s3-pro` (berbayar). Jika layanan gagal atau lambat, kalimat itu dibacakan suara cadangan.

## Progres dan kualitas gambar

Progres disimpan ke `progres.json` di folder data aplikasi setiap 10 detik dan saat ditutup: tingkat dan XP penonton, gelombang, HP tembok, rekor, cadangan kakek, dan daftar blokir. Setelah dibuka lagi, permainan menunggu 45 detik supaya penonton sempat memesan, lalu gelombang yang terputus dimulai dari awal. Tampilan gift tidak disimpan. Data penonton yang tidak datang selama 90 hari dihapus. Berkas berisi nama dan ID penonton, dan tidak terenkripsi.

- **Sesi baru** memulai kampung dari awal, tetapi tingkat penonton dan rekor tetap.
- **Hapus semua progres** menghapus semuanya, termasuk berkasnya. Daftar blokir tetap berlaku.
- Skenario uji (`--scenario`) tidak membaca atau menulis progres, kecuali ditambah `--simpan`.

Kualitas gambar turun otomatis bila FPS di bawah 40 dan naik lagi setelah lancar. Host bisa mengunci tingkatnya di panel. Untuk mengukur satu tingkat, pakai `--kualitas=0`, `1`, atau `2`.

## Serangan dari tap dan gift

Prajurit yang selesai makan menunggu di markas (GDD §4A). Tap atau `serang` membuatnya maju 8 detik; tap berikutnya mengembalikan hitungan ke 8 detik. Setelah habis ia pulang, dengan HP dan tingkat yang tetap.

- Hitungan waktu hanya berjalan saat prajurit di lapangan, jadi tidak hangus selama mutasi atau menunggu giliran.
- Saat lapangan penuh, yang sudah bertugas 45 detik digantikan. Sisa waktu gift-nya disimpan untuk giliran berikutnya.
- Gift hanya berpengaruh ke pertempuran bila host memilih **Efek gift: UJI TEMPUR (simulator)**. Default tetap visual saja. Katalog sintetisnya ada di `Config.GIFT_CATALOG`.
- Semburan Kuah: 200 damage dibagi ke semua zombie di jalurnya, jeda 8 detik untuk semua pemain, dan paling banyak 25% HP gelombang. Ulti yang belum bisa dipakai disimpan, paling banyak 3 per prajurit. Damage ulti tidak memberi XP.
- `--otomatis` memakai aturan lama, yaitu prajurit bertempur tanpa tap. Skenario uji tampilan seperti `30v30` dan `troll` juga memakainya.

Meniru tap penonton: nyalakan **Tap otomatis** di panel simulator (semua penonton tap tiap 3 detik), tekan **Semua tap sekali**, atau klik layar game. Klik dihitung sebagai satu tap dari setiap penonton yang punya prajurit.

Langkah playtest dua pemain:

1. Jalankan `godot --path game -- --scenario=serang --panel`. Tunggu Akbar dan Sari berdiri di markas.
2. Tekan **Akbar tap**. Hanya Akbar yang maju, dan ia pulang setelah 8 detik.
3. Tekan **Akbar tap** lagi saat ia pulang, lalu sekali lagi setelah ia sampai. Prajurit yang sama maju lagi.
4. Ulangi dengan **Sari "serang"**.
5. Tekan **Mulai gelombang** dan menangkan hanya dengan tap.
6. Ulangi dengan **Akbar Donat 20 dtk** dan **Panggil troll** untuk melihat Semburan Kuah.

`--scenario=semburan` memperagakannya otomatis. `tests/tap_report.gd` membandingkan gelombang tanpa dan dengan gift.

## Konfirmasi antrean

Setiap pesanan `bakso` yang diterima tampil dengan nama di kotak hijau, paling lama 3 detik. Nama dibagi per halaman, sekitar 9 sampai 12 nama. Bila lebih dari kira-kira 27 orang memesan sekaligus, sisanya disebut sebagai jumlah. Nomor antrean disembunyikan saat prajurit yang kembali ikut mengantre, karena urutannya tidak pasti.

Untuk mengukurnya, dan membandingkan dengan build lama, salin berkas ujinya ke build itu lalu jalankan di keduanya:

```bash
godot --path game --resolution 1080x1920 --script res://tests/queue_confirm_ab.gd -- --label=B
```

## Menguji

Jalankan dari folder utama repo.

```bash
# Uji aturan (GDD §24), tanpa jendela
godot --headless --path game --script res://tests/run_tests.gd

# Uji tombol simulator pada scene lengkap, tanpa jendela
godot --headless --path game --script res://tests/run_scene_tests.gd

# Laporan gelombang runtuh menurut jumlah penonton
godot --headless --path game --script res://tests/balance_report.gd

# Uji tampilan dan performa 30 prajurit melawan 30 zombie selama 60 detik
godot --path game --resolution 1080x1920 -- --scenario=30v30 --seconds=60

# Perisai personal dengan dua akun sintetis
godot --path game -- --scenario=perisai --panel

# Lonjakan 100.000 like dalam satu event, dilihat di layar
godot --path game -- --scenario=likes100k
```

Skenario `likes100k` mengirim 7 like lagi setelah jatah 150 damage habis, sehingga cadangan menjadi 499.875 dan kredit baru 2/5. Skenario `gift` mengirim gift kepada prajurit aktif pada detik ke-20. Skenario `troll` langsung memulai gelombang medium. Skenario `batas` menempatkan Akbar tepat di dalam dan Sari tepat di luar area hantaman troll; hanya HP Akbar yang turun. Skenario `perisai` memakai dua akun: Akbar mendapat 19 like pada detik ke-2, event yang sama dikirim ulang pada detik ke-4, like ke-20 datang pada detik ke-6, dan 50 like saat jeda pada detik ke-12. Skenario `tingkat` menampilkan ketiga prajurit dan versi emasnya. Skenario `10k` meniru 10.000 penonton dengan 1.000 event per detik; yang tampil tetap paling banyak 100 prajurit dan 30 pelanggan. Skenario lain: `demo` dan `runtuh`. Tambahkan `--panel` untuk menampilkan tombol simulator. Panel host tidak dibuka bersama `--seconds`, kecuali ditambah `--host`. Tombol **Sesi baru** menghentikan skenario dan memulai permainan kosong.

## Susunan kode

| Folder | Isi |
|---|---|
| `adapters/` | Simulator event. Adapter LIVE nanti menghasilkan bentuk event yang sama. |
| `core/` | Aturan permainan. Tidak bergantung pada tampilan. |
| `view/` | Dunia 3D, HUD, suara, panel simulator. Hanya membaca state. |
| `tests/` | Uji aturan dan laporan keseimbangan. |

Semua angka ada di `core/config.gd`.

## Asumsi yang belum disetujui

GDD v0.4 belum menetapkan hal-hal ini. Nilainya hanya titik awal untuk playtest.

- Cara mendapat XP, batas kesulitan 300%, dan anggaran waktu gelombang (`DIFFICULTY_REFERENCE_DPS`). Lihat bagian P1 di GDD §15.
- Tingkat tertinggi dipakai otomatis; pemain belum bisa memilih bakso yang lebih rendah.
- Prajurit yang naik tingkat mendapat tambahan HP maksimum, tetapi luka lamanya tidak sembuh.
- Komentar dibacakan secara bawaan di simulator. Untuk LIVE, sebaiknya mulai dari mati.

- Cadangan like disimpan ke gelombang berikutnya dan tidak diubah menjadi perbaikan tembok.
- Damage zombie ke prajurit 5 per detik. Isi gelombang 10, 14, 10, lalu 24 zombie, sebelum dikali kesulitan otomatis. Gelombang berat dulu 60 zombie; dikecilkan karena 10 sampai 20 penonton selalu langsung kalah.
- Giant Troll muncul satu di gelombang 3 (medium) dan satu di gelombang 4 (berat). HP 1.500 dan damage tembok 20 per detik berasal dari GDD. Hantamannya setiap 3 detik mengurangi 20 HP semua prajurit di sekitarnya, setelah aba-aba 0,9 detik.
- Jika gelombang berat dimenangkan, gelombang berikutnya bertambah 12 zombie dan satu troll sampai kampung runtuh.
- Gift hanya mengubah penampilan (`GIFT_VISUAL_ONLY`).
- "Penonton turun" berarti tidak ada komentar dan like baru. Prajurit yang sudah ada tetap bertempur.
- Satu lemparan kakek maksimal 50 damage dan totalnya maksimal 15% HP gelombang. Kelebihan satu lemparan mengenai zombie di sekitar sasaran. Untuk kembali ke angka lama, ubah `THROW_DAMAGE_CAP` ke 100 dan `WAVE_LIKE_PERCENT` ke 30.
- Perisai personal: like hanya mengisi progres setelah prajuritnya bertempur di lapangan. Kelebihan like dalam satu kiriman tidak disimpan untuk perisai berikutnya. Kampung runtuh juga menghapus masa jeda. Semua like tetap masuk cadangan kakek.
- Prajurit yang gugur bisa memesan lagi setelah 10 detik.
- Pelanggan yang belum selesai makan saat kampung runtuh kembali ke antrean.

## Batasan

- Perisai personal hanya untuk simulator. Atribusi like per ID dari TikTok belum diverifikasi (GDD §14A).
- Model 3D disusun dari bentuk dasar mengikuti gambar di `docs/concepts/`. Prajurit, pelanggan dan zombie mengikuti uraian GDD §18 karena gambarnya belum ada. Rumah kampung juga belum punya gambar acuan. Tulang dan animasi lengkap belum ada. Suara dibuat dari rumus di `view/sfx.gd`. Tidak ada aset pihak ketiga.
- Saringan nama dan komentar memakai daftar kata pendek. Kata baru, bahasa daerah dan sindiran bisa lolos, jadi host harus siap menekan bisu dan blokir.
- Saat lapangan penuh (100 prajurit) dan ada yang menunggu, prajurit yang sudah bertempur minimal 45 detik pulang, mulai dari yang paling lama. Penontonnya mengetik "serang" untuk maju lagi tanpa makan dari awal, bergiliran dengan pelanggan baru. HP-nya kembali penuh dan tingkatnya tetap. Pemberitahuan tampil di layar dan dibacakan narator; balasan pribadi ke penonton butuh sambungan LIVE.
- Laporan keseimbangan tanpa like: 5 penonton runtuh di gelombang 3, 10 sampai 20 di gelombang 5, 30 di gelombang 6, dan 60 di gelombang 11.
- Saat ada lebih dari 36 prajurit, hanya sekitar 14 nama prajurit tampil sekaligus dan digilir setiap 4 detik.
- Saat 30 lawan 30, sebagian nama disembunyikan agar tidak bertumpuk.
