# Bakso Mutant: Zombie Defense

Panduan kerja bersama Codex dan Claude untuk folder `bakso_vs_zombie`.

## Mulai dari sini

- Baca [GDD aktif v0.4](docs/GAME_DESIGN_DOCUMENT.md) dan [CHANGELOG](CHANGELOG.md) sebelum mengubah desain atau implementasi. Gunakan GDD untuk detail mekanik, §15 untuk cakupan P0, dan §24 untuk kriteria penerimaan dan keputusan terbuka.
- Baseline v0.3 berada pada tag `v0.3` (commit `775d32e`). Baseline ini masih pra-produksi dan berisi dokumentasi desain. Periksa kondisi workspace saat memulai sesi untuk mengetahui implementasi dan pengujian terbaru.
- Ikuti arahan pengguna terbaru. Perlakukan angka balancing, batas entitas, target performa, gaya visual, dan spesifikasi perangkat sebagai usulan atau bahan verifikasi sesuai statusnya di GDD. Catat keputusan desain yang disetujui di GDD dan CHANGELOG saat keputusan berubah.

## Prioritas pengembangan

- Mulai dari P0 di Godot 4 dengan GDScript dan simulator event lokal. Buktikan alur komentar → pelanggan bernama → antre → makan → mutasi → bertempur, serta lemparan Duo Kakek dan satu siklus kampung runtuh lalu dibangun kembali. Uji keterbacaan pada tampilan vertikal 9:16.
- Pisahkan adapter event, state permainan, dan tampilan. Gunakan ID event serta ID pengguna stabil untuk deduplikasi dan satu avatar aktif per pengguna. Batasi antrean dan spawn sejak awal, beri status kapasitas yang akurat, dan pertahankan hasil tempur saat kualitas visual diturunkan. Tambahkan layanan backend sesuai kebutuhan prototipe.
- Pertahankan rasio Duo Kakek. Lima like sah memberi satu kredit bernilai 25 potensi damage. Empat hit dasar mengalahkan zombie HP 100. Gabungkan kredit saat lonjakan dengan batas dua animasi lemparan per detik untuk kedua kakek. Catat sisa dan cadangan, dan tampilkan damage aktual saat mengenai target. Terapkan batas damage kakek per gelombang sesuai GDD §6.
- Sesuaikan gelombang berikutnya berdasarkan performa pertahanan. Pertahankan jalur progres dan kemenangan gratis. Saat kampung runtuh, vendor, gerobak, dan kedua kakek selamat, pertahanan kembali ke level awal, dan progres gratis tetap tersedia.
- Pisahkan progres gratis persisten dari buff gift per sesi. Dalam desain yang disetujui, buff berakhir paling lambat saat kampung runtuh atau LIVE berakhir. Aturan saat karakter gugur masih terbuka.

## Aset dan integrasi LIVE

- Gunakan karakter, visual, dan audio orisinal atau dengan lisensi yang sesuai untuk penggunaan komersial dan siaran. Catat asal dan lisensi aset. Saring username dan teks yang akan ditampilkan atau dibacakan TTS.
- Gunakan event sintetis untuk pengembangan lokal. Ikuti gerbang verifikasi di GDD §14A sebelum mengaktifkan akses event LIVE, like-to-damage, atau gift-to-combat secara publik. Pertahankan `GIFT_VISUAL_ONLY` atau `GIFT_OFF` sebagai default produksi. Rancang siaran untuk host atau moderator manusia dengan kontrol jeda, mute, dan stop.

## Git dan serah terima

- Mulai dengan `git status --short --branch` dan tinjau perubahan yang relevan. Hormati pekerjaan pengguna dan agen lain. Jika perubahan bertumpang tindih, koordinasikan sebelum mengedit bagian yang sama.
- Kerjakan perubahan kecil sesuai permintaan. Verifikasi berdasarkan kriteria GDD yang relevan dan laporkan hasil uji aktual, termasuk bagian yang belum diuji.
- Akhiri dengan ringkasan perubahan, file yang disentuh, keputusan atau asumsi penting, dan pekerjaan yang masih terbuka. Sertakan perintah uji yang dijalankan agar agen berikutnya dapat mengulanginya. Buat commit atau push sesuai arahan pengguna.
