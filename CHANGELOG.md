# Changelog

## v0.4 — 27 Desember 2026
- Damage Duo Kakek dari like dibatasi per gelombang. Angka awal 30% total HP musuh masih usulan; rasio 5 like = 25 damage potensial tetap.
- Kesulitan tidak diturunkan saat penonton berkurang. Kampung boleh runtuh, tukang bakso bersembunyi sampai tidak ada zombie, lalu membangun kembali dari level 1.
- Tembok memiliki HP dan pulih sendiri secara bertahap. Angka HP, pemulihan, damage musuh ke tembok, dan kecepatan layanan warung masih usulan.
- Peran host tidak diubah untuk sementara. Pemangkasan cakupan P0 masih menunggu keputusan.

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
