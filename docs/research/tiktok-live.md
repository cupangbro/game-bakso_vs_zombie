# Riset sambungan TikTok LIVE

Diperiksa 28 Desember 2026. Ini riset saja: tidak ada akun yang disambungkan dan tidak ada kode konektor di repo. Bukan nasihat hukum.

## Kesimpulan

- **Belum ditemukan API resmi TikTok** yang bisa dipakai pengembang umum untuk membaca komentar, like, dan gift LIVE. Yang tersedia adalah alat pihak ketiga.
- **Event API TikFinity tidak bisa dipakai di Mac Mini**, karena membutuhkan aplikasi desktop yang hanya ada untuk Windows.
- **Di Mac, data yang dibutuhkan bisa dibaca lewat pustaka tidak resmi** seperti `tiktok-live-connector`. Pembuatnya sendiri menyebutnya hasil rekayasa balik dan belum siap produksi. Penggunaannya berisiko dan belum terbukti diizinkan TikTok.
- **Saran:** tetap memakai simulator sampai Rian memilih jalur di bawah. Gerbang GDD §14A tetap berlaku.

## Pilihan

| Pilihan | Jalan di Mac | Komentar, like, gift | Status |
|---|---|---|---|
| Program resmi LIVE Interactive Games | Belum diketahui | Belum diketahui | Isi halaman pendaftarannya tidak terbaca. Sebuah sumber pihak ketiga menyebut belum ada formulir atau program pengembang untuk perpustakaan game LIVE Studio. Perlu ditanyakan ke TikTok. |
| TikFinity Event API | Tidak, Windows saja | Ya | Butuh satu PC Windows yang meneruskan event ke Mac. Versi peramban TikFinity jalan di Mac, tetapi tanpa Event API. |
| `tiktok-live-connector` (Node.js) | Seharusnya bisa, belum diuji | Ya | Tidak resmi. Memerlukan server tanda tangan Euler Stream dengan batas gratis. Membaca LIVE publik tidak memerlukan login. |
| Euler Stream (WebSocket terkelola) | Seharusnya bisa, belum diuji | Ya | Layanan pihak ketiga. Harga tidak tertera di halaman yang terbaca. |

## Dampak ke desain game

- **Like per pemain.** Event like di `tiktok-live-connector` memuat pengguna, `likeCount`, dan `totalLikeCount`. Jadi perisai 20 like mungkin dilakukan, tetapi kelengkapan dan ketepatannya belum terukur. Jika TikTok menggabungkan atau tidak mengirim sebagian like, progres seorang pemain bisa kurang. Uji ini wajib sebelum perisai dipakai di LIVE.
- **Gift beruntun.** Gift bertipe streak dikirim berulang dan baru selesai saat `repeatEnd` bernilai true. Adapter hanya boleh meneruskan gift saat streak selesai supaya tidak terhitung dobel.
- **ID event.** Game membutuhkan ID event yang stabil. Belum diperiksa apakah setiap event dari konektor membawanya.
- **Pembaca komentar.** Menurut TechCrunch (Agustus 2025), aturan TikTok menyatakan kreator bertanggung jawab atas semua yang terjadi di LIVE, termasuk dari alat pihak ketiga seperti pembaca komentar. Karena itu narator punya saringan, bisu, dan blokir.
- **Siaran tanpa pengawasan.** Sebuah panduan pihak ketiga (September 2026) menyebut siaran statis, kosong, atau berulang diperlakukan sebagai konten berkualitas rendah. Ini sejalan dengan GDD: sesi terawasi, bukan 24/7. Peran host tidak diubah.
- **Umur.** Panduan resmi TikTok menetapkan 18 tahun ke atas untuk memulai LIVE dan mengirim gift.

## Yang perlu diputuskan Rian

1. Menanyakan jalur resmi ke TikTok lebih dulu, memakai daftar pertanyaan di GDD §14A. Ini saran saya.
2. Jika tidak ada jalur resmi, pilih antara PC Windows dengan TikFinity atau pustaka tidak resmi di Mac. Keduanya bergantung pada pihak ketiga dan membawa risiko pada akun.

Uji pertama sebaiknya hanya membaca data, tanpa mengirim pesan dan tanpa login.

## Sumber

- [TikFinity: dukungan Mac dan Windows](https://blog.tikfinity.com/?p=16198), 4 September 2026
- [README tiktok-live-connector 2.4.4](https://unpkg.com/tiktok-live-connector@2.4.4/README.md)
- [Euler Stream](https://www.eulerstream.com)
- [Panduan Komunitas TikTok: akun dan fitur](https://www.tiktok.com/community-guidelines/en/accounts-features)
- [TikTok Developer Guidelines](https://developers.tiktok.com/docs/en/our-guidelines-developer-guidelines). Halaman ini tidak menyebut data LIVE.
- [Pendaftaran LIVE Interactive Games](https://cp-game.tiktok.com/interactive-game-registration). Hanya keterangan umum yang terbaca.
- [TikLive Games tentang perpustakaan game LIVE Studio](https://tiklivegames.io/articles/tiktok-live-studio-interactive-games-library), 19 November 2026. Penjual game pihak ketiga.
- [TechCrunch tentang pedoman kreator LIVE](https://techcrunch.com/2025/08/15/tiktoks-new-guidelines-add-subtle-changes-for-live-creators-ai-content-and-more/), 15 Agustus 2025
- [streamer.guide tentang aturan LIVE](https://streamer.guide/guides/tiktok-live-rules), 4 September 2026. Pihak ketiga.
