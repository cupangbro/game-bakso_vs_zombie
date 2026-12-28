# Retensi LIVE dan konfirmasi antrean bernama

Rian menyetujui pengujian konfirmasi antrean bernama dalam maksimal **3 detik setelah event diterima game**. Penonton dapat mengetik `bakso` untuk ikut dan melihat umpan balik saat namanya benar-benar masuk antrean, termasuk ketika area permainan sudah ramai.

## Riset gameplay

| Referensi | Mekanik | Penerapan di Kampung Nusantara |
|---|---|---|
| [Marbles on Stream](https://steamcommunity.com/app/1170970?l=english) | Satu perintah chat memasukkan penonton ke balapan. | Pertahankan `bakso` sebagai perintah masuk dan perlihatkan konfirmasi sebelum makanan disajikan. |
| [Stream Raiders](https://www.youtube.com/watch?v=fa0m2vMpiBU) | Penonton membentuk pasukan dan menunggu hasil pertempuran bersama. | Tampilkan ancaman berikutnya dan hitung mundurnya agar penonton yang baru masuk memahami situasi. |
| [King of the Castle](https://www.team17.com/news/king-of-the-castle-announcement) | Voting penonton memengaruhi keputusan permainan. | Uji dua pilihan gratis saat rebuild, misalnya perkuat tembok atau percepat warung. Perlihatkan pilihan yang menang dan hasilnya. |
| [Stream Avatars](https://www.streamavatars.com/) | Penonton punya avatar yang bisa dikenali dan bekerja sama menghadapi boss. | Sorot nama pada momen yang berarti, seperti mutasi dan saat perisai menahan hantaman. |

Playtest Glickman dkk. menemukan bahwa peserta lebih nyaman ketika dapat memperkirakan kapan perhatian diperlukan untuk menonton dan kapan untuk berinteraksi. Voting di antara gelombang bisa diuji sebagai eksperimen tersendiri. Contoh game di atas mendokumentasikan mekanik partisipasi. Dampaknya terhadap durasi tonton Bakso vs Zombie masih berupa hipotesis. [Studi Glickman dkk.](https://joseph.seering.org/papers/Glickman_etal_2018_Design_Challenges.pdf#page=8)

## Kriteria penerimaan di simulator

- Mulai pencatatan tepat saat game menerima event komentar `bakso`. Akhiri pada frame 9:16 pertama ketika nama terfilter dan status masuk antrean benar-benar tampil dan terbaca. Event yang hanya masuk ke buffer belum dihitung terlihat.
- Tampilkan contoh seperti **Rian masuk antrean · #7** ketika posisi FIFO bisa dihitung dengan akurat. Jika posisi berubah atau beberapa jalur antrean bergantian, tampilkan status yang bisa dipastikan. Saat warung tutup sementara, jelaskan bahwa pesanan akan dilayani setelah warung buka.
- Pada uji penerimaan, semua pesanan yang diakui harus tampil dalam 3 detik. Catat jumlah diterima, tampil, terlewat, dan ditolak, serta p50, p95 dan maksimum untuk konfirmasi yang tampil. Konfirmasi terlewat tetap dihitung sebagai kegagalan target.
- Uji satu pesanan, 10 pesanan sebelum satu frame, trafik berkelanjutan dengan komentar/gift, nama panjang atau sama, event duplikat, pengguna yang sudah aktif, antrean penuh dan rebuild. Saat kapasitas penyajian konfirmasi terlampaui, ukur cakupan dan tampilkan status kapasitas yang jujur. Uji pengecualian itu sebelum menjanjikan target untuk trafik LIVE.
- Gunakan ID event internal atau ID sintetis untuk rekonsiliasi. Pada antrean penuh, cooldown atau event duplikat, jangan tampilkan konfirmasi masuk yang keliru. Periksa area aman dengan antarmuka LIVE menutupi bagian bawah. Uji nama tanpa narasi agar hasil tetap berguna saat audio dibisukan.

## Perbandingan sebelum dan sesudah

1. **A** memakai build Claude `02fccbc` dengan kabar masuk pada feed bersama. **B** memakai build dari dasar yang sama dengan konfirmasi bernama. Pertahankan kamera, host, ekonomi, gelombang, dan tombol interaksi yang sama. Salin seed dan jadwal event pada simulator. Uji voting di luar perbandingan ini.
2. **Playtest manusia.** Tampilkan cuplikan vertikal mulai dari pertengahan sesi pada kelompok berbeda dengan urutan A/B seimbang. Catat mampu menemukan cara bergabung, melihat nama sendiri, waktu ke aksi pertama, aksi kedua dalam 60 detik, serta durasi tonton bila peserta bebas meninggalkan tayangan. Gunakan kelompok baru untuk setiap varian bila memungkinkan.
3. **LIVE terawasi bila akses disetujui.** Jalankan beberapa pasangan sesi A/B pada slot waktu sebanding dan selang-selingkan urutan. Ukur durasi tonton dari analitik dan proporsi penonton baru yang mengetik `bakso` bila tersedia data pembagi yang sah. Untuk aksi kedua, gunakan penonton yang berhasil bergabung sebagai pembagi dan hitung aksi gameplay valid dari pemain unik dalam 60 detik. Simpan angka agregat, jumlah sampel dan konteks sesi. Data yang tidak tersedia ditandai belum terukur. [Analitik TikTok Studio](https://seller-us.tiktok.com/university/essay?from=feature_guide&identity=1&knowledge_id=8418309721360171&role=2)

Data simulator menunjukkan kecepatan dan cakupan konfirmasi. Kesimpulan tentang perilaku penonton memerlukan data playtest manusia atau siaran yang bisa dibandingkan.

## Baseline terukur pada build Claude

Build `02fccbc` dijalankan dalam Godot 4.8 dengan rendering 9:16 pada Mac mini M6. Nama di bawah berasal dari simulator. Pengukuran pertama mencatat waktu dari pengiriman event sintetis ke frame yang menampilkan kabar masuk dalam feed.

| Skenario A | Pesanan diterima | Konfirmasi bernama di feed | Waktu konfirmasi pertama |
|---|---:|---:|---:|
| Satu pesanan | 1 | 1 dalam 3 detik | sekitar 160 ms |
| Sepuluh pesanan sebelum frame yang sama | 10 | 2 dalam 3 detik | sekitar 163 ms |

Kedua nama yang terlihat pada burst adalah dua pesanan terakhir. Angka antrean menunjukkan 10. Prototipe memakai feed bersama, sehingga nama yang tergeser sebelum terlihat tidak mendapat konfirmasi antrean bernama pada sampel ini. Build B dan respons penonton A/B belum terukur.
