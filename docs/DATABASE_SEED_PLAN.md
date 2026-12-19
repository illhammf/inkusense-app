# InkuSense — Rencana Seed Kartu Komunikasi (dari mockup)

Terakhir diperbarui: 2026-12-19 (Tahap 03B lanjutan). **Rencana, belum diterapkan.** Tanpa gambar.

Sumber: `docs/tampilan_rancangan/` (4 layar). Struktur tabel: `DATABASE_DESIGN.md` bagian 6.3 dan 14.

Aturan:
- Semua kartu di sini **global** (`owner_child_id = null`) dan dikelola operator.
- `image_path` diisi nanti, setelah gambar berlisensi diunggah ke bucket `content`.
- `icon_name` hanya memakai ikon yang sudah dikenali `SimbolModel`; sisanya kosong (tampil ikon cadangan).
- Warna mengikuti opsi A (bagian 14.2), menunggu keputusan 14.6-1.
- Butir bertanda ⚠ bergantung pada keputusan 14.6.

## 1. Kategori

| slug | name | sort_order |
|---|---|---|
| kebutuhan | Kebutuhan | 1 |
| kegiatan | Kegiatan | 2 |
| perasaan | Perasaan | 3 |

## 2. Kata pembuka (`card_type = 'starter'`)

| label | color_role | Warna di mockup |
|---|---|---|
| saya | orang | biru |
| mau | aksi | hijau |
| merasa | aksi | hijau |

`category_starters`:

| Kategori | Posisi 1 | Posisi 2 |
|---|---|---|
| kebutuhan | saya | mau |
| kegiatan | saya | mau |
| perasaan | saya | merasa |

"Semua" memakai pembuka Kebutuhan ⚠ (14.6-2).

## 3. Kartu kata (`card_type = 'word'`)

Kolom kategori berisi `kategori:urutan`. `Semua` = `communication_cards.sort_order`. Sembilan urutan pertama mengikuti layar "Semua" pada mockup.

| Semua | label | spoken_text | Kategori | color_role | Warna di mockup | icon_name |
|---|---|---|---|---|---|---|
| 1 | makan | | kebutuhan:2, kegiatan:9 | aksi | hijau | restaurant_outlined |
| 2 | minum | | kebutuhan:3 | aksi | hijau | local_drink_outlined |
| 3 | toilet | | ⚠ kebutuhan:13 | benda | hijau | |
| 4 | mandi | | kebutuhan:7, kegiatan:2 | aksi | hijau | |
| 5 | bermain | | kegiatan:8 | aksi | hijau | toys_outlined |
| 6 | tidur | | kegiatan:12 | aksi | hijau / oranye | nights_stay_outlined |
| 7 | senang | | perasaan:1 | perasaan | hijau / oranye | sentiment_satisfied_outlined |
| 8 | sedih | | perasaan:2 | perasaan | hijau / oranye | sentiment_dissatisfied_outlined |
| 9 | tolong | | kebutuhan:12 | sosial | toska | help_outline |
| 10 | lapar | | kebutuhan:1 | perasaan | hijau | |
| 11 | pipis | | kebutuhan:4 | aksi | hijau | |
| 12 | BAB | ⚠ buang air besar | kebutuhan:5 | aksi | hijau | |
| 13 | cuci tangan | | kebutuhan:6 | aksi | hijau | |
| 14 | sikat gigi | | kebutuhan:8, kegiatan:3 | aksi | hijau | |
| 15 | ganti baju | | kebutuhan:9 ⚠ (+ kegiatan:4 bila menggantikan berpakaian) | aksi | hijau | |
| 16 | istirahat | | kebutuhan:10, kegiatan:10 | aksi | oranye | |
| 17 | sakit | | kebutuhan:11, perasaan:8 | perasaan | oranye | local_hospital_outlined |
| 18 | bangun | | kegiatan:1 | aksi | hijau | wb_sunny_outlined |
| 19 | berpakaian ⚠ | | kegiatan:4 | aksi | hijau | |
| 20 | sarapan | | kegiatan:5 | aksi | hijau | restaurant_outlined |
| 21 | ke sekolah | | kegiatan:6 | aksi | hijau | school_outlined |
| 22 | belajar | | kegiatan:7 | aksi | hijau | menu_book_outlined |
| 23 | pulang | | kegiatan:11 | aksi | hijau | |
| 24 | marah | | perasaan:3 | perasaan | hijau | mood_bad_outlined |
| 25 | takut | | perasaan:4 | perasaan | oranye | |
| 26 | bingung | | perasaan:5 | perasaan | hijau | |
| 27 | capek | | perasaan:6 | perasaan | oranye | |
| 28 | bosan | | perasaan:7 | perasaan | hijau | |
| 29 | tenang | | perasaan:9 | perasaan | hijau | |
| 30 | selesai | | ⚠ kegiatan:13 | sosial | (hanya di saran) | |

Ringkasan: 30 kartu kata, 13 di Kebutuhan, 13 di Kegiatan, 9 di Perasaan. Lima kartu ada di dua kategori: makan, mandi, sikat gigi, istirahat, sakit.

## 4. Ungkapan cepat (`card_type = 'phrase'`)

| label | spoken_text | Kategori | color_role |
|---|---|---|---|
| Saya ingin ditemani | Saya ingin ditemani | perasaan:1 | sosial |
| Saya butuh istirahat | Saya butuh istirahat | perasaan:2 | sosial |
| Tolong bantu saya | Tolong bantu saya | perasaan:3 | sosial |

Mockup hanya menampilkan ungkapan di tab Perasaan. Kategori lain dapat diberi ungkapan setelah dibahas dengan dosen.

## 5. Saran di mockup (tidak di-seed)

"Saran AI • Kegiatan makan" (makan, minum, selesai), "Waktu makan" (lapar, minum, selesai), dan "Jadwal siang" (belajar, bermain, istirahat) dihitung dari jadwal aktif. Saran tidak disimpan sebagai data seed (`DATABASE_DESIGN.md` 14.5).

## 6. Sebelum seed diterapkan

1. Jawaban keputusan 14.6.
2. Gambar berlisensi untuk 30 kartu kata, 3 pembuka, dan 3 ungkapan. Mockup bukan sumber gambar.
3. Seed ditulis sebagai migration atau skrip terpisah di 03C-3, berjalan idempoten (aman dijalankan ulang, kunci `slug`/`label`).
