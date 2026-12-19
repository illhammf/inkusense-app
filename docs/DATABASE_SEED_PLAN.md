# InkuSense — Rencana Seed Kartu Komunikasi (dari mockup)

Terakhir diperbarui: 2026-12-19 (Tahap 03C-1b). **Ditulis sebagai `supabase/seed.sql` dan sudah diterapkan di project uji Mumbai `kmjxxwxkfptksjvnqtjm`** (bagian 6), lalu di project Singapore lewat Supabase CLI saat 03C-2 (dilaporkan pemilik project, tidak diverifikasi langsung oleh AI). Tanpa gambar.

Sumber: `docs/tampilan_rancangan/` (4 layar). Struktur tabel: `DATABASE_DESIGN.md` bagian 6.3 dan 14.

Aturan:
- Semua kartu di sini **global** (`owner_child_id = null`) dan dikelola operator.
- `image_path` diisi nanti, setelah gambar berlisensi diunggah ke bucket `content`.
- `icon_name` hanya memakai ikon yang sudah dikenali `SimbolModel`; sisanya kosong (tampil ikon cadangan).
- Warna mengikuti opsi A (keputusan 14). Keputusan 14.6 sudah dijawab; tidak ada butir yang menunggu.
- Seed idempoten. Kuncinya: `slug` kategori, `(card_type, lower(label))` kartu global, `(card_id, category_id)` tautan, dan `(starter_key, position)` susunan pembuka.

## 1. Kategori dan pembuka bawaan

| slug | name | default_starter | sort_order |
|---|---|---|---|
| kebutuhan | Kebutuhan | mau | 1 |
| kegiatan | Kegiatan | mau | 2 |
| perasaan | Perasaan | merasa | 3 |

Tab "Semua" bukan kategori. Strip kosongnya menampilkan "saya mau" (keputusan 15).

## 2. Kata pembuka

Kartu `card_type = 'starter'`:

| label | color_role | Warna di mockup |
|---|---|---|
| saya | orang | biru |
| mau | aksi | hijau |
| merasa | aksi | hijau |

`starter_sequences` (menggantikan `category_starters`):

| starter_key | Posisi 1 | Posisi 2 | Strip |
|---|---|---|---|
| mau | saya | mau | "saya mau" |
| merasa | saya | merasa | "saya merasa" |

Pembuka `none` tidak punya baris: kartu diucapkan tanpa pembuka.

## 3. Kartu kata (`card_type = 'word'`)

Kolom "Kategori" berisi `kategori:urutan`. Kolom "Semua" = `communication_cards.sort_order`; sembilan urutan pertama mengikuti layar "Semua" pada mockup. Kolom "Pengganti" = `starter_override` (kosong = ikut kategori).

| Semua | label | spoken_text | Kategori | Pengganti | color_role | Warna di mockup | icon_name |
|---|---|---|---|---|---|---|---|
| 1 | makan | | kebutuhan:2, kegiatan:9 | | aksi | hijau | restaurant_outlined |
| 2 | minum | | kebutuhan:3 | | aksi | hijau | local_drink_outlined |
| 3 | toilet | ke toilet | kebutuhan:13 | | benda | hijau | |
| 4 | mandi | | kebutuhan:7, kegiatan:2 | | aksi | hijau | |
| 5 | bermain | | kegiatan:8 | | aksi | hijau | toys_outlined |
| 6 | tidur | | kegiatan:12 | | aksi | hijau / oranye | nights_stay_outlined |
| 7 | senang | | perasaan:1 | | perasaan | hijau / oranye | sentiment_satisfied_outlined |
| 8 | sedih | | perasaan:2 | | perasaan | hijau / oranye | sentiment_dissatisfied_outlined |
| 9 | tolong | | kebutuhan:12 | none | sosial | toska | help_outline |
| 10 | lapar | | kebutuhan:1 | merasa | perasaan | hijau | |
| 11 | pipis | | kebutuhan:4 | | aksi | hijau | |
| 12 | BAB | buang air besar | kebutuhan:5 | | aksi | hijau | |
| 13 | cuci tangan | | kebutuhan:6 | | aksi | hijau | |
| 14 | sikat gigi | | kebutuhan:8, kegiatan:3 | | aksi | hijau | |
| 15 | ganti baju | | kebutuhan:9 | | aksi | hijau | |
| 16 | istirahat | | kebutuhan:10, kegiatan:10 | | aksi | oranye | |
| 17 | sakit | | kebutuhan:11, perasaan:8 | merasa | perasaan | oranye | local_hospital_outlined |
| 18 | bangun | | kegiatan:1 | | aksi | hijau | wb_sunny_outlined |
| 19 | berpakaian | | kegiatan:4 | | aksi | hijau | |
| 20 | sarapan | | kegiatan:5 | | aksi | hijau | restaurant_outlined |
| 21 | ke sekolah | | kegiatan:6 | | aksi | hijau | school_outlined |
| 22 | belajar | | kegiatan:7 | | aksi | hijau | menu_book_outlined |
| 23 | pulang | | kegiatan:11 | | aksi | hijau | |
| 24 | marah | | perasaan:3 | | perasaan | hijau | mood_bad_outlined |
| 25 | takut | | perasaan:4 | | perasaan | oranye | |
| 26 | bingung | | perasaan:5 | | perasaan | hijau | |
| 27 | capek | | perasaan:6 | | perasaan | oranye | |
| 28 | bosan | | perasaan:7 | | perasaan | hijau | |
| 29 | tenang | | perasaan:9 | | perasaan | hijau | |
| 30 | selesai | | kebutuhan:14, kegiatan:13 | none | sosial | (hanya di saran) | |

Ringkasan: 30 kartu kata; 14 di Kebutuhan, 13 di Kegiatan, 9 di Perasaan. Enam kartu ada di dua kategori: makan, mandi, sikat gigi, istirahat, sakit, selesai. `berpakaian` dan `ganti baju` tetap dua kartu (keputusan 17).

### Pemeriksaan pembuka semua kartu

Kalimat = pembuka efektif + `spoken_text` (atau label bila kosong).

| Pembuka bawaan | Kartu tanpa pengganti → kalimat | Kartu yang **diganti** |
|---|---|---|
| Kebutuhan, `mau` | saya mau makan / minum / pipis / buang air besar / cuci tangan / mandi / sikat gigi / ganti baju / istirahat; "saya mau ke toilet" | lapar → `merasa` ("saya merasa lapar", bukan "saya mau lapar"); sakit → `merasa`; tolong → `none` ("tolong", bukan "saya mau tolong"); selesai → `none` ("selesai") |
| Kegiatan, `mau` | saya mau bangun / mandi / sikat gigi / berpakaian / sarapan / ke sekolah / belajar / bermain / makan / istirahat / pulang / tidur | selesai → `none` |
| Perasaan, `merasa` | saya merasa senang / sedih / marah / takut / bingung / capek / bosan / tenang | sakit → `merasa` (sama dengan bawaan) |
| "Semua" | Kartu tanpa pengganti memakai pembuka kategori pertamanya: senang → "saya merasa senang"; tidur → "saya mau tidur"; istirahat → Kebutuhan, "saya mau istirahat" | Sama dengan kolom kiri |

Tiga perbaikan kata dibuat lewat `spoken_text`, bukan pembuka:
- `toilet` diucapkan "ke toilet" agar kalimatnya "saya mau ke toilet";
- `BAB` diucapkan "buang air besar" (keputusan 18);
- label kartu tetap seperti di mockup.

Kalimat dapat dicek ulang di database dengan `supabase/verification/seed_checks.sql` (S03 per tab, S04 untuk "Semua").

## 4. Ungkapan cepat (`card_type = 'phrase'`)

`starter_override` selalu `none` (dipaksa constraint): ungkapan diucapkan sebagai kalimat utuh.

| label | spoken_text | Kategori | color_role |
|---|---|---|---|
| Saya ingin ditemani | Saya ingin ditemani | perasaan:1 | sosial |
| Saya butuh istirahat | Saya butuh istirahat | perasaan:2 | sosial |
| Tolong bantu saya | Tolong bantu saya | perasaan:3 | sosial |

Mockup hanya menampilkan ungkapan di tab Perasaan. Kategori lain dapat diberi ungkapan setelah dibahas dengan dosen.

## 5. Saran di mockup (tidak di-seed)

"Saran AI • Kegiatan makan" (makan, minum, selesai), "Waktu makan" (lapar, minum, selesai), dan "Jadwal siang" (belajar, bermain, istirahat) dihitung dari jadwal aktif. Saran tidak disimpan sebagai data seed (`DATABASE_DESIGN.md` 14.5).

## 6. Status dan langkah berikutnya

1. `supabase/seed.sql` ditulis dan diterapkan di project uji 2026-12-19. Hasilnya di bagian 6.1.
2. Penerapan ke project utama: setelah migration 03C-2 disetujui, lewat Supabase CLI (`db push --include-seed`, dengan dry-run dulu) atau SQL Editor sebagai cadangan. Perintah persisnya ada di `supabase/README.md` (Persiapan 03C-2, langkah 6).
   - Dokumentasi Supabase melarang `--include-seed` di database produksi untuk data contoh/uji.
   - Seed ini berbeda: isinya konten global aplikasi tanpa data pengguna, dan idempoten.
   - Keputusan memakai cara mana tetap milik pemilik project.
3. Gambar berlisensi untuk 30 kartu kata, 3 pembuka, dan 3 ungkapan belum ada. Mockup bukan sumber gambar.

### 6.1 Hasil di project uji (2026-12-19)

Seed dijalankan dua kali di uji kering (satu transaksi, dibatalkan), lalu dua kali lagi setelah migration diterapkan.

Di Tahap 03C-1b (migration ke-10), seed dijalankan lagi:
- dua kali di uji kering;
- sekali di project uji setelah migration diterapkan.

Snapshot isinya tetap 3 / 36 / 39 / 4 dengan md5 isi yang sama di setiap putaran. Migration ke-10 tidak menyentuh tabel konten.

- **Jumlah setiap kali:** 3 kategori, 36 kartu (3 pembuka, 30 kata, 3 ungkapan), 39 tautan kategori, 4 susunan pembuka. 36 label global unik.
- **Tidak ada data ganda:** md5 isi `card_categories`, `communication_cards` (termasuk ID), `card_category_links`, dan `starter_sequences` sama persis sebelum dan sesudah seed kedua. Label ganda: 0.
- **S01 (kartu per tab):** Kebutuhan 14 kata, Kegiatan 13 kata, Perasaan 9 kata dan 3 ungkapan.
- **S02 (ringkasan):** kartu lintas kategori adalah makan, mandi, sikat gigi, istirahat, sakit, dan selesai. Kata tanpa kategori: 0.
- **S03/S04 (kalimat):** sama dengan bagian 3. Contohnya:

| Kartu | Kalimat |
|---|---|
| lapar | saya merasa lapar |
| sakit | saya merasa sakit |
| toilet | saya mau ke toilet |
| BAB | saya mau buang air besar |
| tolong, selesai | tanpa pembuka ("tolong", "selesai") |
| 3 ungkapan | kalimat utuh, tanpa pembuka |
