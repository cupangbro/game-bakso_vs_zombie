# Changelog

## Belum dirilis
- Implementasikan paket GDD §4A di simulator: jendela serang tap, markas, gift sintetis, dan Semburan Kuah. Angka ulti masih usulan: 200 damage, jeda 8 detik, batas 25% HP gelombang.
- Mode gift "visual saja" dan "mati" langsung menghentikan waktu serang dan ulti dari gift yang sudah berjalan.
- Rapikan gerakan prajurit: kerumunan tidak lagi melompat atau menumpuk di gerbang dan markas, nama tidak berkedip, dan hanya delapan prajurit yang berdiri di markas.
- Sebar lemparan Duo Kakek sepanjang gelombang (biasanya 25 damage per lemparan), tanpa mengubah batas 15% per gelombang dan 50 per lemparan. Layar menjelaskan saat mereka butuh like atau jatahnya habis.
- Perbaiki Giant Troll yang tidak pernah memukul saat pasukan besar. Ia kini memukul begitu dihadang, dan pukulan yang sudah diangkat tetap mendarat.
- Rian menyetujui eksperimen simulator untuk serangan 8 detik dari tap atau `serang`. Saat timer habis, prajurit kembali ke markas dan bisa maju lagi sebagai avatar yang sama.
- Tetapkan gift sintetis 10/20/30 detik dan ulti Semburan Kuah untuk Donat ke atas. Catat checklist uji terpadu di GDD §24.

## P2 bagian pertama di simulator — 28 Desember 2026
- Simpan progres antarsesi: tingkat dan XP penonton, gelombang, HP tembok, rekor, cadangan kakek, dan daftar blokir. Penyimpanan tahan mati mendadak. Tampilan gift tidak disimpan.
- Tambah kualitas gambar otomatis yang tidak memengaruhi hasil tempur.
- Perbaiki cadangan progres: berkas utama yang rusak langsung disisihkan, sehingga tidak menimpa cadangan yang masih baik.
- Tambah konfirmasi masuk antrean dengan nama, terpisah dari kabar lain, dengan target tampil paling lama 3 detik. Alat ukur A/B ada di `game/tests/queue_confirm_ab.gd`.
- ID event belum disimpan, jadi deduplikasi setelah aplikasi dibuka lagi menunggu adapter LIVE.

## P1 di simulator — 28 Desember 2026
- Tambah tiga tingkat mutasi dari XP gratis: Prajurit Biasa, Prajurit Besi dan Berserker, masing-masing dengan model dan suara senjata sendiri. Gift tetap hanya visual.
- Tambah kesulitan otomatis untuk gelombang berikutnya. Kesulitan tidak turun saat penonton pergi dan kembali ke awal setelah kampung runtuh.
- Tambah narator dengan saringan nama dan komentar, serta panel host di jendela terpisah.
- Tambah pilihan suara Fish Audio untuk narator, diatur dari panel host, dengan suara bawaan sistem sebagai cadangan.
- Tambah suara tempur dan pengecilan efek suara saat narator bicara. Rumah dan pohon kampung diperbarui, dan angka damage tidak lagi tertutup panel atas atau menimpa nama troll.
- Perbaiki saringan nama: angka pengganti huruf dan huruf berulang kini dikenali.
- Tambah [riset sambungan TikTok LIVE](docs/research/tiktok-live.md). Belum ada akun atau konektor yang disambungkan.
- Tambah skenario `10k` untuk melihat 10.000 penonton tiruan.
- Perbaiki gelombang yang macet: zombie yang menggigit di luar batas kejar kini bisa diserang prajurit dan Duo Kakek.
- Atas keputusan Rian: saat lapangan penuh, prajurit terlama istirahat dan digantikan yang antre. Penontonnya diberi tahu untuk mengetik "serang" agar maju lagi.
- Rapikan layar saat ramai: nama digilir, pemberitahuan "serang" memakai kotak kuning, dan panel bawah pindah ke dalam area yang tidak tertutup antarmuka TikTok.
- Gelombang berat mulai dari 24 zombie (sebelumnya 60) supaya 10 sampai 20 penonton punya peluang menang.
- Percepat penyaringan nama saat ribuan event masuk.
- Angka P1 masih usulan dan menunggu playtest Rian.

## Karakter mengikuti konsep A — 28 Desember 2026
- Ganti model sementara Pak Bakso, gerobak, Brontol dan Jebrag mengikuti gambar di `docs/concepts/`. Grumblok mendapat lumut, mahkota batu dan ikat pinggang dari konsepnya.
- Duo Kakek menghadap penonton saat santai dan berbalik ke arah zombie sebelum barang dilempar. Sandal dan baskom yang dilempar memakai warna konsep.
- Ganti model pelanggan (empat variasi), prajurit dan zombie Cungkring mengikuti uraian GDD §18. Gambar konsepnya belum ada, jadi bentuknya masih usulan.
- Aturan permainan tidak berubah.

## Perisai personal di simulator — 27 Desember 2026
- Terapkan perisai dari 20 like per pemain sesuai GDD §6, lengkap dengan gelembung, status di atas nama, suara, tombol simulator dan skenario `perisai`.
- Perbaikan dari review: tombol Sesi baru menghentikan skenario demo dan event yang belum terkirim.
- Like tanpa ID pemain diterima untuk Duo Kakek dan tidak mengisi perisai siapa pun.

## Giant Troll di P0 — 27 Desember 2026
- Tambah Giant Troll Grumblok di gelombang medium dan berat, atas masukan playtest Rian. Hantamannya didahului aba-aba dan mengenai area.
- Perbaikan dari review: kepalan terangkat sejak awal aba-aba, garis batas hantaman sama dengan radius damage, dan label troll tidak lagi menutupi nama pemain atau angka damage.
- Gelombang ketiga menjadi 10 zombie dan satu troll (total HP 2.500), dari sebelumnya 18 zombie. Dengan 18 zombie dan troll, 10 penonton gratis kadang kalah di gelombang ini.

## Balancing Duo Kakek — 27 Desember 2026
- Rian menyetujui batas gabungan Duo Kakek sebesar 15% total HP awal gelombang dan maksimal 50 damage aktual per lemparan termasuk splash.
- Rian menyetujui uji simulator untuk perisai personal. 20 like yang teratribusi ke ID pemain memicu perisai 3 detik bagi prajuritnya dengan cooldown 30 detik.
- Perbaiki uji performa yang mengabaikan `--resolution`, sehingga gambar dirender lebih kecil dari 1080×1920.

## Prototipe P0 — 27 Desember 2026
- Tambah prototipe lokal Godot 4 di `game/`: simulator event, antrean, prajurit, zombie, Duo Kakek, tembok, siklus runtuh dan bangun kembali, serta uji otomatis.
- Perbaikan dari review: status antrean dipisah dari ucapan gift, gift menjalankan animasi mutasi kosmetik, HUD memisahkan cadangan like dari kredit berikutnya, dan jendela dibuka tegak 9:16.
- Asumsi yang belum disetujui tercatat di `game/README.md`. GDD v0.4 tidak berubah.

## Konsep visual P0 — 27 Desember 2026
- Tetapkan Kampung Nusantara sebagai identitas dunia dan [Duo Kakek konsep A Jawa–Papua](docs/concepts/duo-kakek-a-jawa-papua.png) sebagai acuan visual V02 dan V03 untuk P0. Brontol berlatar Yogyakarta dan Jebrag berlatar Jayapura.
- Rian memilih [konsep A — Pak Bakso Klasik dan gerobaknya](docs/concepts/pak-bakso-a.png) sebagai acuan visual V01 untuk P0.

## v0.4 — 27 Desember 2026
- Damage Duo Kakek dari like dibatasi per gelombang. Angka awal 30% total HP musuh masih usulan; rasio 5 like = 25 damage potensial tetap.
- Kesulitan tidak diturunkan saat penonton berkurang. Kampung boleh runtuh, tukang bakso bersembunyi sampai tidak ada zombie, lalu membangun kembali dari level 1.
- Tembok memiliki HP dan pulih sendiri secara bertahap. Angka HP, pemulihan, damage musuh ke tembok, dan kecepatan layanan warung masih usulan.
- Peran host tidak diubah untuk sementara. Cakupan P0 disetujui untuk Godot 4 dengan tombol simulator lokal, nama dan teks sintetis, efek suara dasar, satu mutasi dan satu jenis zombie.
- Tiga gelombang tetap diikuti satu gelombang berat. Uji kampung runtuh dan dibangun kembali dalam satu sesi. Aplikasi memulai sesi baru setiap dibuka.
- Tunda TTS dan moderasinya, kesulitan otomatis, penyimpanan lintas sesi, pemulihan crash, uji 10.000 penonton, kualitas grafis otomatis, backend Rust, database, dashboard dan audio tempur lengkap.
- Izinkan lemparan terakhir Duo Kakek sebesar sisa jatah gelombang di bawah 25 poin. Hanya damage aktual yang mengurangi cadangan dan jatah.
- Pisahkan uji performa dan keterbacaan 30 prajurit melawan 30 zombie di 9:16 dari uji satu event sintetis berisi 100.000 like.

## v0.3 — 27 Desember 2026
- Konsolidasi keputusan terbaru: Godot MIT sebagai engine MVP; rate limiter, entity cap, adaptive quality dan backpressure.
- Desain overload 10.000 viewer/identitas logis dengan batas unit visual, FIFO, batching like dan damage yang dapat direkonsiliasi.
- Enam opsi visual 3D; rekomendasi A+B masih menunggu pilihan final. Audio combat, budget polyphony, TTS termoderasi.
- Dunia/progres gratis persisten lintas sesi; animasi dan peningkatan statistik gift hanya sementara pada sesi LIVE yang sama. Mode combat membutuhkan konfirmasi TikTok, default visual-only.
- Sesi LIVE terawasi, hibernasi, checkpoint dan recovery, bukan unattended 24/7.
- Scaling dari satu Mac mini M6, offload ke homelab/mesin kedua berdasarkan bottleneck, upgrade Mac Studio M5 Max apabila GPU/RAM renderer membatasi. Target benchmark belum teruji.
- Acceptance test tambahan dan keputusan yang masih terbuka.

## v0.2 — 26 Desember 2026
- Import utuh GDD dari review pack sebelumnya: gameplay, mutasi, Adaptive Throw Power, DDS, rebirth, konsep karakter, riset kebijakan dan rencana produksi.
