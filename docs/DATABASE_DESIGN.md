# InkuSense — Desain Database (Tahap 03A)

Terakhir diperbarui: 2026-12-19 (Tahap 03C-1b). **Status: 10 migration v1 di `supabase/migrations/` (termasuk perbaikan review 03C-1b) sudah diterapkan dan diuji di project uji Mumbai `kmjxxwxkfptksjvnqtjm`. Sejak 03C-2, migration dan seed yang sama juga ada di project Singapore (`xiuxpanpxzmzljlggmeh`)**, diterapkan lewat Supabase CLI (2026-12-19, dilaporkan pemilik project, tidak diverifikasi langsung oleh AI). Hasil uji ada di `DATABASE_RLS_MATRIX.md` bagian 6. Keputusan di bagian 12; validasi di bagian 13; desain kartu di bagian 14 (keputusan 14.6 sudah dijawab). Bagian 12–14 **mengalahkan** isi bagian sebelumnya bila bertentangan. Bila dokumen ini berbeda dengan migration, yang berlaku adalah migration.

Dokumen terkait: [DATABASE_ERD.md](DATABASE_ERD.md), [DATABASE_RLS_MATRIX.md](DATABASE_RLS_MATRIX.md), [DATABASE_IMPLEMENTATION_PLAN.md](DATABASE_IMPLEMENTATION_PLAN.md).

Label yang dipakai: **[KODE]** terbukti dari source code · **[USUL]** rekomendasi desain · **[?]** belum diketahui.

## 1. Ringkasan kebutuhan

Sumber: arahan dosen (`PROJECT_CONTEXT.md` bagian 4), mockup `docs/tampilan_rancangan/`, dan kode.

| Kebutuhan | Dampak pada data |
|---|---|
| Komunikasi lewat kartu bergambar, kategori, kalimat, suara | Kategori + kartu; riwayat kalimat |
| Kebutuhan tiap anak berbeda | Profil anak; kartu dan pengaturan per anak |
| Konten dikelola operator/caregiver | Konten global (operator) vs konten privat anak (caregiver) |
| Jadwal membantu anak | Jadwal per anak, pengulangan, status per tanggal |
| Riwayat untuk caregiver dan penelitian | Riwayat per anak, tidak dihapus otomatis |
| AI hanya memberi saran | Tidak perlu tabel; saklar per anak, default mati |
| Login tetap diperlukan | Semua data privat terikat akun + RLS |

Mockup memuat tombol **"Pengasuh"**, kategori **Semua / Kebutuhan / Kegiatan / Perasaan**, strip kalimat, ungkapan cepat, dan saran berdasarkan rutinitas. Kode sekarang belum punya mode pengasuh, kategorinya berbeda (Makan, Minum, Emosi, Aktivitas, Sekolah, Bantuan), dan mockup bernama **"TemanBicara AAC"**, bukan InkuSense. **[?]** Apakah mockup ini target resmi (lihat bagian 12).

## 2. Kondisi database

Diperiksa 2026-12-19 lewat koneksi read-only; rincian di `docs/sql/01_inspection_results.md`.

| Item | Status |
|---|---|
| Project | `xiuxpanpxzmzljlggmeh`, Singapore, Nano, paket Free, tanpa backup |
| Project uji | `kmjxxwxkfptksjvnqtjm` (Mumbai, bernama `inkusense`): hanya untuk menguji migration 03C-1 lewat MCP `supabase-inkusense-test`; tidak dipakai aplikasi. 2026-12-19: 10 migration dan seed diterapkan; uji skenario 176/176 lulus (Storage dan Edge Function belum diuji) |
| Schema `public` | **Kosong**: 0 tabel, 0 view, 0 policy. Satu function bawaan Supabase (`rls_auto_enable`) |
| Schema lain | Hanya schema bawaan Supabase; tidak ada tabel lama |
| Trigger di `auth.users` | Tidak ada |
| Storage | 0 bucket, 0 policy |
| Extension | `pgcrypto`, `uuid-ossp`, `pg_stat_statements`, `supabase_vault`, `plpgsql` |
| Akun Auth | 0 |
| RLS otomatis tabel baru di `public` | Aktif (event trigger `ensure_rls`) |
| Hak bawaan tabel baru | `anon`/`authenticated` mendapat TRUNCATE, REFERENCES, TRIGGER, MAINTAIN; harus dicabut di migration |
| Auth | Email + Confirm email aktif; Anonymous dan Google mati; Site URL `http://localhost:3000` |

## 3. Audit source code

### 3.1 Tabel yang dipanggil aplikasi [KODE]

| Tabel | Operasi | Kolom yang dipakai | Pemanggil |
|---|---|---|---|
| `profiles` | select `*` by id; update; insert | id, email, full_name, phone | `profile_service.dart` |
| `kontak_pendamping` | select (user_id), insert, update (id), delete (id / user_id) | id, user_id, nama, nomor_telepon, hubungan, created_at | `profile_service.dart` |
| `riwayat_ekspresiku` | select, insert, delete | user_id, emosi_terdeteksi, skor_keyakinan | `riwayat_service.dart` |
| `riwayat_captionku` | sda | user_id, teks_hasil, durasi_audio | sda |
| `riwayat_isyaratku` | sda | user_id, kata_isyarat, status_berhasil | sda + `isyaratku_provider.dart` |
| `riwayat_simbolku` | sda | user_id, kalimat_disusun, suara_diputar | `riwayat_service.dart` |
| `riwayat_ingatku` | sda | user_id, score, total_questions | sda |
| `riwayat_jadwalku` | sda | user_id, judul_kegiatan, deskripsi, is_completed | sda |
| `riwayat_aktivitas` | insert (cabang `default`) | fitur, judul, deskripsi, detail, status | Tidak pernah tercapai: keenam fitur punya cabang sendiri |
| `ingatku_data` | select, urut id | id, kategori, nama_objek, deskripsi, cara_penggunaan, gambar_url, pertanyaan, pilihan_a–d, jawaban_benar | IngatKu |
| `simbolku_data` | select, urut created_at | id, title, category, icon_name, image_url, created_at | `simbolku_service.dart` |
| `tutorial_isyaratku_data` | select by tipe_isyarat (`SIBI`/`BISINDO`) | id (int), tipe_isyarat, judul, image_url | `tutorial_isyarat_service.dart` |
| `isyaratku_kamus` | select kata | kata | `dictionary_service.dart` |

RPC: `delete_user_account` (tanpa parameter). Edge Function, Storage, Realtime: **tidak ada pemanggilan**. Trigger: hanya disebut komentar di `auth_service.dart` ("SQL trigger" membuat profil).

### 3.2 Temuan yang memengaruhi desain [KODE]

1. `skor_keyakinan`, `durasi_audio`, `total_questions` selalu dikirim `0`; `suara_diputar` dan `status_berhasil` selalu `true`. Kolom ini tidak membawa informasi.
2. `emosi_terdeteksi` sebenarnya berisi **teks yang diucapkan** (TTS), bukan emosi. Tidak ada deteksi emosi.
3. `teks_hasil` CaptionKu adalah transkripsi suara sekitar, sehingga dapat memuat ucapan **orang lain**.
4. `riwayat_jadwalku` mencatat "Menambah Jadwal" dengan `is_completed = true`. Ini log pengelolaan, bukan komunikasi anak.
5. Hapus riwayat dari layar Riwayat mengirim hanya `id` ke enam tabel; update/delete kontak juga hanya `id`. Keamanannya **harus** dijamin RLS.
6. `IsyaratKuProvider.saveToHistory` menulis juga untuk tamu (anonymous).
7. Insert `profiles` mengirim `email` (duplikat `auth.users`). `avatar_url` disimpan di user metadata berupa path asset, bukan file unggahan.
8. Belum ada konsep profil anak. `WelcomeProfileScreen` (nama, usia) ada tetapi tidak dipakai.
9. Riwayat dibatasi 50 baris per fitur dan sisanya dihapus (M-03).

### 3.3 Data lokal [KODE] dan arah sinkronisasi [USUL]

| Data lokal | Isi | Usulan |
|---|---|---|
| `jadwalku_schedules` | id string, title, dateTime, repeatOption (Tidak/Harian/Mingguan), hiddenDates, ringtone, ringtoneType, customPath, uri | Jadwal dan status per tanggal disinkronkan (v2). Pilihan nada, path file, URI, ID alarm **tetap lokal** |
| Rekaman `custom_voice_*.m4a`, file musik pilihan | audio | **Tetap lokal** (data suara sensitif; path hanya berlaku di perangkat itu) |
| `CACHED_INGATKU_DATA`, `simbolku_cache_data`, cache tutorial, kamus | salinan konten | Cache satu arah dari server |
| `saved_email`, token sesi SDK | auth | Tetap lokal, dikelola seperti Tahap 02 |
| sqflite `activities`, `ingatku_scores` | tidak dipakai | Tidak dijadikan acuan |

### 3.4 Per fitur

| Fitur | Sekarang [KODE] | Data di server [USUL] |
|---|---|---|
| Authentication, Google, Guest | Supabase Auth; tamu = anonymous sign-in | `auth.users` (bawaan). Tamu: baca konten saja |
| Profil pengguna | metadata + `profiles` | `profiles` |
| Profil anak | Tidak ada | `child_profiles`, `child_caregivers` |
| IsyaratKu | tutorial, kamus, riwayat | konten + `communication_events` (`sign`) |
| CaptionKu | riwayat teks | `communication_events` (`speech_caption`) |
| EkspresiKu | riwayat teks | `communication_events` (`tts_text`) |
| SimbolKu | `simbolku_data`, riwayat kalimat | `card_categories`, `communication_cards`, `communication_events` (`symbol_sentence`) |
| IngatKu | konten, skor | `ingatku_data`, `quiz_attempts` |
| JadwalKu | lokal | `schedules`, `schedule_completions` (v1, keputusan 11) |
| Riwayat komunikasi | 6 tabel digabung di klien | `communication_events` |

## 4. Pendekatan yang dipertimbangkan

| | Pendekatan | Kelebihan | Kekurangan |
|---|---|---|---|
| A | Tiru persis 13 tabel yang dipanggil kode | Aplikasi jalan tanpa ubah kode | Tanpa profil anak; enam tabel riwayat kembar; kolom palsu; migrasi data di kemudian hari |
| B | Rancang ulang total dengan nama baru | Paling bersih | Semua service harus diubah, termasuk yang sudah baik |
| **C (disarankan)** | Skema bersih berbasis profil anak; **pertahankan** tabel lama yang sudah baik (`profiles`, `kontak_pendamping`, `ingatku_data`, `tutorial_isyaratku_data`, `isyaratku_kamus`); ganti `riwayat_*` dan `simbolku_data` | Memenuhi arahan dosen tanpa menulis ulang yang tidak perlu; database kosong sehingga tidak ada data yang dimigrasi | `riwayat_service`, `simbolku_service`, `profile_service`, dan `isyaratku_provider` harus diubah sebelum fitur riwayat/simbol berfungsi |

## 5. Daftar tabel

**v1:**

| Tabel | Mengapa perlu |
|---|---|
| `profiles` | Dipakai kode; data akun |
| `kontak_pendamping` | Dipakai kode |
| `child_profiles` | Arahan #8, #9; subjek semua data anak |
| `child_caregivers` | Banyak anak ↔ banyak pendamping |
| `communication_events` | Pengganti 4 tabel riwayat komunikasi |
| `quiz_attempts` | Skor IngatKu (bukan komunikasi) |
| `card_categories`, `communication_cards` | Pengganti `simbolku_data`; konten global + per anak |
| `card_category_links` | Satu kartu di beberapa kategori, berurutan (bagian 14) |
| `starter_sequences` | Susunan kartu untuk setiap kata pembuka (bagian 14.4); menggantikan `category_starters` |
| `schedules`, `schedule_completions` | JadwalKu per anak (keputusan 11) |
| `ingatku_data`, `tutorial_isyaratku_data`, `isyaratku_kamus` | Dipakai kode; konten referensi |
| `app_operators` | Menentukan siapa boleh mengubah konten global |

**v2** (dibuat saat fiturnya dibangun): `child_card_settings`, `communication_event_cards`, `caregiver_invitations`.

**Tidak dibuat:** `riwayat_*`, `riwayat_aktivitas`, tabel role/permission umum (cukup `child_caregivers.role` dan `app_operators`), tabel ekspresi atau kebutuhan terpisah (cukup kategori kartu), tabel saran AI, tabel preferensi akun, level komunikasi.

## 6. Rancangan kolom

Konvensi: `id uuid primary key default gen_random_uuid()` kecuali disebut lain; `timestamptz` UTC; `created_at timestamptz not null default now()`; `updated_at` diisi trigger. Teks wajib memakai `check (btrim(x) <> '')`. Pilihan terbatas memakai `check`, bukan tipe enum, agar mudah diubah.

### 6.1 Identitas

**`profiles`** (1:1 dengan `auth.users`)

| Kolom | Tipe | Aturan |
|---|---|---|
| id | uuid PK | FK `auth.users(id)` **on delete cascade** |
| full_name | text | null, ≤ 120 |
| phone | text | null, ≤ 30 |
| created_at, updated_at | timestamptz | |

Tanpa `email`: sumbernya `auth.users`. Perlu ubah `profile_service.updateProfile`.

**`kontak_pendamping`**: id; user_id uuid not null default `auth.uid()` FK `auth.users` cascade; nama text not null; nomor_telepon text not null ≤ 30; hubungan text not null check in (`Orang Tua`,`Wali`,`Guru`,`Saudara`,`Lainnya`) [KODE: pilihan di layar]; created_at; updated_at. Index `(user_id, created_at)`.

**`child_profiles`**

| Kolom | Tipe | Aturan |
|---|---|---|
| id | uuid PK | |
| display_name | text | not null, ≤ 60; boleh nama panggilan |
| tts_rate | numeric(3,2) | null; check 0.10–1.00 (kode memakai 0.5) |
| ai_suggestions_enabled | boolean | not null default false |
| created_at, updated_at | timestamptz | |

Sengaja **tanpa** usia/tahun lahir (V-23), diagnosis, atau foto (minimalkan data anak).

**`child_caregivers`**: child_id uuid FK cascade; user_id uuid FK `auth.users` cascade; role text check in (`owner`,`editor`,`viewer`); created_at. PK `(child_id, user_id)`. Index `(user_id)`. **Tepat satu `owner` per anak**: unique index parsial `(child_id) where role = 'owner'` (V-01). Maksimal 10 anak per akun, diperiksa di RPC `create_child_profile` (V-05).

**`app_operators`**: user_id uuid PK FK `auth.users` cascade; created_at. Diisi hanya lewat dashboard.

### 6.2 Komunikasi dan belajar

**`communication_events`**

| Kolom | Tipe | Aturan |
|---|---|---|
| id | uuid PK | boleh dibuat klien (aman diulang saat sinkronisasi) |
| child_id | uuid | not null, FK `child_profiles` cascade |
| recorded_by | uuid | default `auth.uid()`, FK `auth.users` **set null** |
| kind | text | not null check in (`symbol_sentence`,`tts_text`,`speech_caption`,`sign`) |
| text_content | text | not null, tidak kosong, ≤ 5000 |
| sign_mode | text | null; `SIBI`/`BISINDO`; hanya bila kind = `sign` [USUL] |
| occurred_at | timestamptz | not null default now() |
| created_at | timestamptz | not null default now(); **diisi server**, klien tidak bisa mengirimnya (03C-1b, V-30) |

Index `(child_id, occurred_at desc)`, `(recorded_by)`. Tidak ada update (riwayat tidak diubah). Tanpa batas 50. Klien hanya boleh INSERT kolom `id`, `child_id`, `recorded_by`, `kind`, `text_content`, `sign_mode`, `occurred_at`.

**`quiz_attempts`**: id; child_id not null FK cascade; recorded_by (sda); score smallint not null check 0–100; total_questions smallint not null check **> 0** (03C-1b, V-31; kode lama mengirim 0, jadi harus diperbaiki di 03C-4, M-05); occurred_at; created_at diisi server (klien hanya boleh INSERT `id`, `child_id`, `recorded_by`, `score`, `total_questions`, `occurred_at`). Index `(child_id, occurred_at desc)`.

### 6.3 Konten

**`card_categories`**: id; slug text unique not null (huruf kecil, angka, garis bawah); name text not null ≤ 40; **default_starter** text not null default `none`, check in (`mau`, `merasa`, `none`) = pembuka bawaan tab; sort_order int not null default 0; is_active boolean not null default true; created_at; updated_at. Isi awal: `kebutuhan` (mau), `kegiatan` (mau), `perasaan` (merasa). "Semua" bukan baris, hanya tampilan. Kategori nonaktif hanya terlihat operator.

**`communication_cards`**

| Kolom | Tipe | Aturan |
|---|---|---|
| id | uuid PK | |
| owner_child_id | uuid | null = kartu global; FK `child_profiles` cascade |
| card_type | text | not null default `word`; check in (`word`, `phrase`, `starter`) |
| label | text | not null, ≤ 60 |
| spoken_text | text | null = ucapkan label; ≤ 200; wajib untuk `phrase` |
| starter_override | text | null = ikut `default_starter` kategori; `mau`/`merasa`/`none` = pembuka khusus kartu ini (bagian 14.4). Wajib `none` untuk `phrase`, wajib null untuk `starter` |
| color_role | text | not null; check in (`orang`, `aksi`, `perasaan`, `sosial`, `benda`) (bagian 14.2) |
| image_path | text | null; lokasi di Storage |
| icon_name | text | null; fallback ikon yang sudah didukung `SimbolModel` |
| sort_order | int | not null default 0; urutan di tampilan "Semua" |
| is_active | boolean | not null default true |
| created_by | uuid | default `auth.uid()`; FK `auth.users` set null |
| created_at, updated_at | timestamptz | |

Index `(owner_child_id, sort_order)`. Kolom `category_id` dari 03A **dihapus**, diganti tabel penghubung. Unique index parsial `(card_type, lower(label)) where owner_child_id is null`: kartu global tidak boleh kembar (juga kunci seed). Kartu `starter` selalu global.

**`card_category_links`**: card_id uuid FK `communication_cards` cascade; category_id uuid FK `card_categories` restrict; sort_order int not null; created_at; PK `(card_id, category_id)`; index `(category_id, sort_order)`. Kartu `starter` tidak ditautkan ke kategori (trigger menolak). Tanpa UPDATE dari klien: urutan diubah dengan hapus lalu tambah.

**`starter_sequences`** (menggantikan `category_starters`, 03C-1): starter_key text check in (`mau`, `merasa`); position smallint check 1–5; card_id uuid FK `communication_cards` restrict; created_at; updated_at; PK `(starter_key, position)`. Isi: `mau` = saya, mau; `merasa` = saya, merasa. Kartu yang dirujuk harus `card_type = 'starter'` dan global (trigger memeriksa). Pembuka `none` tidak punya baris.

**`ingatku_data`**: id bigint identity PK; kategori, nama_objek, deskripsi text not null; cara_penggunaan text null; gambar_url, pertanyaan, pilihan_a–pilihan_d, jawaban_benar text not null; check `jawaban_benar in (pilihan_a, pilihan_b, pilihan_c, pilihan_d)` (kuis membandingkan teks) ; created_at; updated_at.

**`tutorial_isyaratku_data`**: id bigint identity PK (kode mewajibkan int); tipe_isyarat text check in (`SIBI`,`BISINDO`); judul text not null; image_url text null. Index `(tipe_isyarat, id)`.

**`isyaratku_kamus`**: id bigint identity PK; kata text not null unique.

### 6.4 Jadwal (v1)

**`schedules`**

| Kolom | Tipe | Aturan |
|---|---|---|
| id | uuid PK | dibuat klien (aman diulang saat sinkronisasi) |
| child_id | uuid | not null, FK `child_profiles` cascade |
| card_id | uuid | null, FK `communication_cards` set null; gambar aktivitas dan sumber saran kartu |
| title | text | not null, tidak kosong, ≤ 80 |
| start_date | date | not null |
| time_of_day | time | not null |
| timezone | text | not null default `Asia/Jakarta` |
| repeat_rule | text | not null default `none`; check in (`none`, `daily`, `weekly`); dari Tidak/Harian/Mingguan. Mingguan = hari yang sama dengan `start_date` (seperti kode sekarang) |
| is_active | boolean | not null default true |
| created_by | uuid | FK `auth.users` set null |
| created_at, updated_at | timestamptz | |

Index `(child_id, start_date)`. Urutan aktivitas dalam sehari = `time_of_day`. Trigger memeriksa: `timezone` harus nama zona IANA; `card_id` harus kartu global atau kartu pribadi anak yang sama, dan bukan kartu `starter`.

**`schedule_completions`**: schedule_id FK cascade; occurrence_date date; status text check in (`done`, `skipped`); recorded_by FK set null; recorded_at timestamptz default now(). PK `(schedule_id, occurrence_date)`. Menggantikan `hiddenDates` ("Selesai untuk hari ini" = `done`). `recorded_by` dan `recorded_at` diisi trigger dari pengguna yang terakhir mengubah status; klien tidak bisa mengirimnya. Trigger hanya berjalan saat INSERT dan UPDATE kolom `status` (03C-1b, V-29), jadi penghapusan akun pencatat hanya mengosongkan `recorded_by` dan tidak mengubah `recorded_at`.

**Tetap lokal di perangkat:** nada dering, jenis nada, path rekaman/musik, URI, dan ID alarm Android. Aplikasi menyimpan pemetaan `schedule_id` → ID alarm secara lokal; ini juga memperbaiki H-03.

**Sinkronisasi (usulan saya, detail di 03C-4):** ID dibuat klien; penghapusan = hard delete; saat online aplikasi mengambil ulang semua jadwal anak aktif (volumenya kecil), sehingga jadwal yang dihapus di perangkat lain ikut hilang; konflik diselesaikan dengan `updated_at` terbaru.

**Keputusan 3 vs keputusan 11:** status per tanggal disimpan di v1, tetapi **tidak ditampilkan sebagai entri Riwayat** sampai v2.

### 6.5 v2

- **`child_card_settings`**: PK `(child_id, card_id)`; is_hidden boolean; sort_order int null. Menyembunyikan/mengurutkan kartu global per anak.
- **`communication_event_cards`**: PK `(event_id, position)`; card_id FK set null; label text not null (salinan sengaja, agar riwayat tetap benar bila kartu diubah/dihapus).
- **`caregiver_invitations`**: id; child_id; role `editor`/`viewer`; code_hash text unique; expires_at; used_at; used_by; created_by. Kode asli tidak disimpan.

Soft delete: tidak dipakai. `is_active` hanya untuk menyembunyikan konten. Kebutuhan tombstone untuk sinkronisasi offline diputuskan di tahap offline.

## 7. Storage [USUL]

| Bucket | Akses | Isi | Path | Batas |
|---|---|---|---|---|
| `content` | baca publik; tulis operator | gambar kartu global, IngatKu, tutorial | `cards/…`, `ingatku/…`, `tutorial/…` | PNG/JPEG/WebP, ≤ 1 MB |
| `child-media` | **privat**; hanya pendamping anak | foto kartu buatan caregiver (saat fitur ada) | `{child_id}/{uuid}.ext` | PNG/JPEG/WebP, ≤ 2 MB |

- Database menyimpan path, bukan `bytea`.
- `ingatku_data.gambar_url` dan `tutorial_…image_url` tetap berisi URL publik penuh agar kode lama bekerja.
- `child-media` memakai signed URL; cache gambar di aplikasi harus memakai path sebagai kunci.
- Tidak ada unggahan audio. Avatar tetap berupa asset aplikasi.
- Bucket publik berarti siapa pun yang tahu URL bisa membuka file: **jangan** menaruh foto anak di `content`.

## 8. Database function, trigger, dan hapus akun

Fungsi pembantu RLS ada di `DATABASE_RLS_MATRIX.md`.

| Nama | Jenis | Fungsi |
|---|---|---|
| `handle_new_user` | trigger `after insert` dan `after update of is_anonymous` di `auth.users`, SECURITY DEFINER | Buat baris `profiles` dari metadata `full_name`/`name`; tamu dilewati. Harus sesederhana mungkin: error di sini menggagalkan pendaftaran |
| `public.create_child_profile(p_display_name, p_tts_rate, p_ai_suggestions_enabled)` | RPC SECURITY DEFINER | Buat anak + relasi `owner` dalam satu transaksi. Menolak tamu; maksimal 10 anak milik per akun (dikunci per akun agar tidak bisa dilewati permintaan bersamaan) |
| `accept_caregiver_invitation(code)` | RPC SECURITY DEFINER (v2) | Validasi hash, masa berlaku, sekali pakai |
| `set_updated_at` | trigger | |
| `protect_child_owner` | trigger di `child_caregivers`, SECURITY DEFINER | Tolak hapus/turunkan `owner` selama anaknya masih ada (juga dari SQL Editor) |
| `purge_owned_children` | trigger `before delete` di `auth.users`, SECURITY DEFINER | Tolak bila akun owner anak yang masih punya pendamping lain; selain itu hapus anak milik akun ini |
| `check_card_category_link`, `check_starter_sequence`, `check_schedule` | trigger validasi (hak pemanggil) | Kartu pembuka tidak masuk kategori; susunan pembuka hanya kartu starter global; zona waktu dan kartu jadwal valid |
| `stamp_schedule_completion` | trigger `before insert or update of status` | Isi `recorded_by`/`recorded_at` status jadwal |

Semua fungsi ada di schema `private`, kecuali RPC `create_child_profile` di `public`. Fungsi pembantu RLS: `DATABASE_RLS_MATRIX.md` bagian 3.

Risiko SECURITY DEFINER: fungsi berjalan dengan hak pemilik dan melewati RLS. Mitigasi wajib: `set search_path = ''` dengan nama objek berkualifikasi penuh; `revoke execute from public, anon` lalu grant seperlunya; selalu periksa `auth.uid()`; tidak menerima `user_id` dari klien; fungsi pembantu ditaruh di schema `private` yang tidak diekspos Data API.

### Hapus akun

`delete_user_account` **tidak diasumsikan ada**. Usul: **Edge Function `delete-account`**, bukan RPC.

Alasan: penghapusan user Auth adalah operasi admin (`service_role` hanya di server), dan file Storage tidak ikut terhapus oleh SQL.

Urutan:
1. Verifikasi JWT pemanggil; `user_id` diambil dari token, bukan dari body. Minta login ulang bila sesi sudah lama.
2. Bila pengguna adalah `owner` tunggal untuk anak yang masih punya pendamping lain: **tolak**, minta alihkan kepemilikan dulu.
3. Hapus file `child-media` milik anak yang akan ikut terhapus.
4. `auth.admin.deleteUser(uid)`. Dalam satu transaksi database: `purge_owned_children` menghapus anak (beserta riwayat, kartu, jadwal), cascade menghapus `profiles`, `kontak_pendamping`, relasi; `recorded_by`/`created_by` di data anak milik bersama menjadi null.

Bila langkah 4 gagal, akun tetap ada dan operasi dapat diulang; file dari langkah 3 sudah terhapus (risiko diterima).

Di aplikasi: ganti `rpc('delete_user_account')` dan **hapus** penghapusan kontak dari klien (menutup H-05).

| Situasi | Hasil |
|---|---|
| Pendamping tunggal | Akun dan seluruh data anak terhapus |
| Ada `owner` lain | Akun terhapus; data anak tetap |
| Owner tunggal, ada `editor`/`viewer` | Ditolak sampai kepemilikan dialihkan |

## 9. Aturan retensi [USUL]

Riwayat disimpan sampai dihapus pendamping atau akun dihapus. Akun tamu anonim menumpuk di `auth.users`; perlu pembersihan berkala (manual dulu).

## 10. Index dan constraint

Selain PK/unique di atas: setiap FK yang dipakai filter diberi index; urutan riwayat memakai `(child_id, occurred_at desc)`; tidak ada index pencarian teks sampai ada kebutuhan. Referential integrity: data anak `cascade` dari anak; atribusi pengguna `set null`; kategori `restrict`.

## 11. Risiko dan asumsi

| # | Hal | Catatan |
|---|---|---|
| 1 | Data anak adalah data pribadi bersifat spesifik (UU 27/2022 PDP); persetujuan orang tua/wali dibutuhkan | Konfirmasi dengan dosen sebelum pengujian dengan anak asli |
| 2 | Server di Singapura = data disimpan di luar Indonesia | Cantumkan di kebijakan privasi |
| 3 | Kebijakan privasi di aplikasi belum menyebut profil anak dan transkripsi ucapan | Perbarui sebelum rilis |
| 4 | CaptionKu dapat menyimpan ucapan orang lain | Simpan hanya atas tindakan pengguna (sudah begitu); beri peringatan |
| 5 | Satu akun dipakai bersama anak dan pengasuh; RLS tidak membedakan siapa yang memegang HP | Mode "Pengasuh" di UI (mis. PIN) hanya pembatas, bukan keamanan |
| 6 | Free tier Supabase dapat menjeda project yang tidak aktif dan tidak menyediakan backup otomatis penuh **[?]** | Cek paket; simpan migration di Git dan ekspor data penelitian berkala |
| 7 | Gambar konten butuh lisensi yang jelas | Terutama bila memakai gambar buatan AI atau pustaka simbol |
| 8 | Asumsi: satu anak ↔ banyak pendamping, satu pendamping ↔ banyak anak; anak tidak punya login sendiri | Sesuai spesifikasi |
| 9 | Asumsi: kategori kartu dikelola operator saja | Caregiver membuat kartu, bukan kategori |

## 12. Keputusan (disetujui 2026-12-10, Tahap 03B)

| # | Keputusan |
|---|---|
| 1 | Fitur personal yang terikat data anak memerlukan profil anak lebih dulu |
| 2 | Nama resmi tetap **InkuSense**; mockup "TemanBicara AAC" hanya referensi desain dari dosen |
| 3 | Log palsu "Menambah Jadwal" dihapus; riwayat perubahan/penyelesaian jadwal ditunda ke v2; fungsi JadwalKu yang ada tidak dihapus |
| 4 | Relasi caregiver–anak many-to-many sejak v1; alur undangan ditunda ke v2 |
| 5 | Kontak pendamping tetap per akun |
| 6 | Akun pemilik proyek calon operator pertama; hak operator hanya lewat mekanisme administratif; pengguna tidak bisa mengubah role sendiri |
| 7 | Tamu hanya membaca konten publik |

Tambahan 2026-12-19:

| # | Keputusan |
|---|---|
| 8 | Semua butir KOREKSI di bagian 13 disetujui |
| 9 | V-05: maksimal 10 profil anak per akun |
| 10 | V-14: konten hanya untuk `authenticated` (termasuk tamu yang sudah sign-in) |
| 11 | `schedules` dan `schedule_completions` masuk v1; undangan pendamping tetap v2 |
| 12 | Satu kartu dapat masuk beberapa kategori lewat tabel penghubung berurutan |
| 13 | Kategori: Kebutuhan, Kegiatan, Perasaan; "Semua" hanya tampilan |

Tambahan 2026-12-19 (Tahap 03C-1, jawaban bagian 14.6):

| # | Keputusan |
|---|---|
| 14 | Warna kartu opsi A: warna mengikuti fungsi kata (14.2) |
| 15 | Tab "Semua" memakai pembuka "saya mau" |
| 16 | `toilet` masuk Kebutuhan; `selesai` masuk Kebutuhan dan Kegiatan |
| 17 | `berpakaian` dan `ganti baju` tetap dua kartu |
| 18 | `BAB` diucapkan "buang air besar" |
| 19 | Status jadwal disimpan di v1 dan baru tampil di Riwayat pada v2 |
| 20 | Koneksi MCP read-only ke project Singapore dilepas sebelum ada data asli (V-27) |
| 21 | Perbaikan desain: pembuka dapat diganti per kartu (`mau`, `merasa`, atau tanpa pembuka), dengan bawaan dari kategori (14.4) |

Tambahan 2026-12-19 (Tahap 03C-1 lanjutan):

| # | Keputusan |
|---|---|
| 22 | Batas 10 anak hanya menghitung anak dengan peran `owner`; peran editor/viewer tidak ikut dihitung |
| 23 | Kategori nonaktif hanya terlihat oleh operator |
| 24 | Hanya kartu pertama yang menentukan pembuka. Pembuka harus bisa dihapus dan tidak boleh muncul dobel bila anak memilih kartu saya/mau/merasa sendiri (catatan UI 03C-4, bagian 14.4) |
| 25 | Project uji Mumbai diterapkan lewat MCP `apply_migration`. Project Singapore nanti hanya lewat Supabase CLI, agar versi migration sama dengan nama file (`supabase/README.md`) |

Menunggu jawaban dosen: V-08, V-25, V-26. Masih terbuka: sumber gambar/teks konten awal beserta lisensinya.

## 13. Validasi desain (Tahap 03B)

Status: **KOREKSI** = desain diubah oleh catatan ini · **KEPUTUSAN** = perlu jawaban pemilik project · **ASUMSI** = dibuktikan lewat hasil inspeksi atau uji · **CATATAN** = risiko yang diterima/didokumentasikan.

### 13.1 Kepemilikan profil anak dan relasi caregiver

| ID | Status | Temuan | Usulan |
|---|---|---|---|
| V-01 | KOREKSI | Desain 03A mengizinkan banyak `owner` per anak dan owner mengubah `role`. Owner A bisa menurunkan atau mengeluarkan owner B, dan aturan hapus akun menjadi rumit | **Tepat satu `owner` per anak**: unique index parsial `(child_id) where role = 'owner'`. Klien tidak punya hak UPDATE pada `child_caregivers` |
| V-02 | KOREKSI | Pengalihan kepemilikan disebut di alur hapus akun, tetapi tidak ada mekanismenya | RPC `transfer_child_ownership(child_id, new_owner)` (v2): hanya owner, target harus sudah pendamping anak itu dan bukan tamu, satu transaksi (owner lama → editor, target → owner) |
| V-03 | CATATAN | Di v1 belum ada undangan, jadi setiap anak hanya punya satu pendamping (owner). Kasus "owner pergi, pendamping lain tertinggal" baru muncul di v2 | Skema many-to-many tetap dibuat di v1 (keputusan 4); aturan v2 diuji saat undangan dibuat |
| V-04 | KOREKSI | `child_caregivers` DELETE: owner bisa menghapus dirinya sendiri | DELETE hanya untuk baris non-owner: owner mengeluarkan editor/viewer; editor/viewer keluar sendiri. Owner keluar = hapus anak atau alihkan dulu |
| V-05 | **DIPUTUSKAN** | Tidak ada batas jumlah profil anak per akun | Maksimal 10, diperiksa di RPC `create_child_profile` |

### 13.2 Penghapusan akun dan data anak

| ID | Status | Temuan | Usulan |
|---|---|---|---|
| V-06 | KOREKSI | Bila akun dihapus langsung dari dashboard (bukan lewat Edge Function), trigger `protect_last_owner` akan menolak cascade dan penghapusan akun gagal dengan error yang membingungkan | `purge_owned_children` (sebelum hapus `auth.users`) menghapus semua anak yang pengguna itu satu-satunya pendampingnya; bila anak masih punya pendamping lain, **tolak dengan pesan jelas** (alihkan kepemilikan dulu). Perilaku sama dari dashboard dan Edge Function |
| V-07 | **TERBUKTI** | `storage.objects` mungkin punya foreign key ke `auth.users` | Q07: tidak ada FK dari Storage; penghapusan akun tidak terhalang |
| V-08 | MENUNGGU DOSEN | Hapus akun menghapus riwayat anak secara permanen, padahal riwayat mungkin dipakai sebagai data penelitian | Hak penghapusan pengguna didahulukan. Data penelitian hanya diambil lewat ekspor anonim yang disetujui sebelum penghapusan. Konfirmasi dengan dosen |
| V-09 | CATATAN | File Storage dihapus sebelum akun; bila penghapusan akun gagal, file sudah hilang | Diterima (03A). Edge Function bersifat dapat diulang |

### 13.3 Profil akun dan tamu

| ID | Status | Temuan | Usulan |
|---|---|---|---|
| V-10 | KOREKSI | Tamu juga dibuat di `auth.users`; trigger `handle_new_user` 03A akan membuat baris `profiles` untuk setiap tamu | Trigger melewati `is_anonymous = true`; tambah trigger `after update of is_anonymous` untuk tamu yang meningkatkan akunnya |
| V-11 | KOREKSI | Q20: saat ini 0 akun. Bila akun dibuat sebelum migration, akun itu tidak punya baris `profiles`. Kode lama memanggil `profiles.insert` saat update kosong, dan insert tidak diizinkan RLS, sehingga edit profil akan gagal | Migration menyertakan **backfill** `profiles` dari `auth.users` non-tamu. Q20 menunjukkan jumlahnya |
| V-12 | KOREKSI | Google mengirim nama di metadata `full_name` atau `name` | Trigger memakai `coalesce` kedua kunci |
| V-13 | ASUMSI | Policy tamu bergantung pada klaim JWT `is_anonymous` | Kolom `is_anonymous` ada (Q20). Klaim JWT diuji saat Anonymous sign-ins diaktifkan (saat ini mati) |
| V-14 | **DIPUTUSKAN: authenticated saja** | Konten hanya untuk `authenticated` (termasuk tamu). Aplikasi menyinkronkan IngatKu di latar belakang saat dibuka **sebelum login**; permintaan itu akan ditolak dan diam-diam memakai cache. Setelah login, konten diambil normal | Usul: tetap `authenticated` saja (role `anon` tanpa hak). Alternatif: beri `anon` hak baca konten agar tersedia sebelum login. Perilaku dicek di perangkat |
| V-15 | CATATAN | `IsyaratKuProvider` menulis riwayat untuk tamu; setelah RLS aktif, simpan akan ditolak | Sesuai keputusan 7; kode diubah pada tahap implementasi (M-07) |

### 13.4 Operator

| ID | Status | Temuan | Usulan |
|---|---|---|---|
| V-16 | CATATAN | Aplikasi belum punya UI pengelolaan konten. Di v1 konten diisi lewat dashboard/SQL Editor yang berjalan sebagai `postgres` dan melewati RLS | Policy operator tetap dibuat untuk tahap caregiver/operator; `app_operators` hanya diisi lewat SQL Editor dan tidak punya hak tulis apa pun dari klien |
| V-17 | CATATAN | Akses dashboard Supabase = akses penuh ke semua data anak | Aktifkan MFA pada akun Supabase; jangan bagikan akses dashboard |

### 13.5 Isolasi data dan keamanan

| ID | Status | Temuan | Usulan |
|---|---|---|---|
| V-18 | **TERBUKTI SEBAGIAN** | Q11: tabel baru mendapat TRUNCATE/REFERENCES/TRIGGER/MAINTAIN untuk `anon`/`authenticated`; function baru bisa dijalankan PUBLIC | Migration: `revoke all` pada setiap tabel dan `revoke execute ... from public, anon` pada setiap function, lalu grant seperlunya; dijalankan sebagai `postgres` |
| V-19 | ASUMSI | Schema `private` tidak boleh diekspos Data API | Belum ada. Dashboard: 2 schema diekspos (kemungkinan `public`, `graphql_public`); pastikan namanya dan jangan tambahkan `private` |
| V-20 | KOREKSI | `private.child_role(child_id)` dipanggil per baris; lambat pada riwayat besar | Policy memakai `child_id in (select private.my_child_ids())` (fungsi mengembalikan anak milik pemanggil) |
| V-21 | CATATAN | View di PostgreSQL melewati RLS secara bawaan | Bila nanti ada view: `with (security_invoker = true)` |
| V-22 | CATATAN | Kode lama menghapus riwayat/kontak hanya dengan `id` | Aman setelah RLS; skenario uji 1 dan 13 membuktikannya |
| V-27 | **DIPUTUSKAN** | Koneksi MCP read-only untuk AI memakai role `supabase_read_only_user` yang **melewati RLS** dan dapat membaca semua data, termasuk `auth` | Koneksi read-only ke project Singapore dilepas sebelum ada data asli (keputusan 20) |
| V-28 | CATATAN | RLS otomatis untuk tabel baru di `public` aktif | Membantu; migration tetap menulis RLS eksplisit |

### 13.6 Data pribadi anak

| ID | Status | Temuan | Usulan |
|---|---|---|---|
| V-23 | KOREKSI | `birth_year` tidak dipakai fitur mana pun, dan arahan dosen #8 justru melarang penyamarataan berdasarkan usia | **Hapus `birth_year` dari v1** |
| V-24 | CATATAN | `display_name` bisa berisi nama lengkap anak | UI menyarankan nama panggilan |
| V-25 | MENUNGGU DOSEN | `text_content` dapat memuat informasi kesehatan ("sakit", "BAB") dan ucapan orang lain (CaptionKu) | Tentukan masa simpan riwayat; untuk sekarang disimpan sampai dihapus pendamping |
| V-26 | MENUNGGU DOSEN | Persetujuan orang tua/wali belum dicatat di mana pun | Konfirmasi dengan dosen sebelum ada tabel persetujuan; tidak dibuat sekarang |

### 13.7 Asumsi dari 03A — status setelah inspeksi

**Terbukti** (2026-12-19): `public` kosong; tidak ada function/trigger/policy/bucket sisa; tidak ada trigger di `auth.users`; tidak ada tabel lama di schema lain; provider Auth dan paket dicatat di bagian 2.

### 13.8 Koreksi setelah review independen (Tahap 03C-1b)

Review independen mereproduksi uji 165/165, tetapi menemukan celah di bawah. Perbaikannya dibuat sebagai migration baru `20261219001000_integrity_fixes.sql`; migration 01–09 tidak diedit.

| ID | Status | Temuan | Perbaikan |
|---|---|---|---|
| V-29 | KOREKSI | Trigger `schedule_completions_stamp` berjalan pada setiap UPDATE. Saat akun pencatat dihapus, FK `on delete set null` ikut memicunya, sehingga `recorded_at` berganti menjadi waktu penghapusan | Trigger menjadi `before insert or update of status`. Uji T-11 |
| V-30 | KOREKSI | `communication_events` dan `quiz_attempts` memberi INSERT tingkat tabel, sehingga klien dapat mengirim `created_at` palsu | INSERT per kolom tanpa `created_at`. Uji T-12 dan C00 |
| V-31 | KOREKSI | `quiz_attempts.total_questions` boleh 0 | Check `total_questions > 0`. Uji T-13 |
| V-32 | CATATAN | `service_role` hanya punya TRUNCATE, REFERENCES, TRIGGER, MAINTAIN di 16 tabel (tanpa SELECT/INSERT/UPDATE/DELETE), tanpa akses schema `private`, dan tidak bisa menjalankan RPC. Perannya BYPASSRLS | Tidak diubah. Hapus akun lewat `auth.admin.deleteUser` diperkirakan tidak butuh hak tabel, karena trigger `purge_owned_children` (SECURITY DEFINER) dan aksi FK berjalan dengan hak pemilik tabel; dibuktikan di 03C-5. Bila Edge Function 03C-5 perlu membaca tabel, berikan hak seperlunya lewat migration baru (`KNOWN_ISSUES.md` M-20) |

## 14. Desain kartu dari mockup

Sumber: `docs/tampilan_rancangan/` (4 layar: Semua, Kebutuhan, Kegiatan, Perasaan). Nama aplikasi tetap InkuSense (keputusan 2).

### 14.1 Yang terlihat di mockup

Susunan layar dari atas ke bawah:
- strip kalimat, sudah berisi kata pembuka;
- tombol "Ucapkan";
- baris saran ("Saran AI • …") atau "Bantuan ungkapan";
- tab kategori;
- grid kartu 3 kolom.

Beberapa kartu muncul di lebih dari satu tab: makan, mandi, sikat gigi, istirahat, sakit, tolong, senang, sedih.

### 14.2 Warna kartu

Mockup **tidak konsisten**: `tidur` hijau di "Semua" tetapi oranye di "Kegiatan"; `senang` dan `sedih` hijau di "Perasaan" tetapi oranye di "Semua". Pada AAC, warna yang berubah antartab membingungkan anak yang mengenali kartu dari warna dan posisinya.

Aturan usulan:
1. Warna ditentukan **per kartu** (`communication_cards.color_role`), bukan per kategori atau posisi. Kartu yang sama selalu berwarna sama di semua tab.
2. Database menyimpan **peran**, bukan kode warna. Kode warna ada di tema aplikasi, sehingga palet bisa diubah dan diuji kontrasnya tanpa mengubah data.
3. Warna tidak pernah menjadi satu-satunya penanda: label teks selalu tampil, dan kontras teks label minimal 4,5:1.
4. Kartu pribadi buatan pendamping memilih salah satu peran yang sama; tidak ada warna bebas.

| `color_role` | Warna usulan | Untuk | Contoh |
|---|---|---|---|
| `orang` | biru | kata ganti, orang | saya |
| `aksi` | hijau | kata kerja, kegiatan, kebutuhan tubuh | mau, merasa, makan, mandi, tidur, pipis |
| `perasaan` | oranye | perasaan dan keadaan tubuh | senang, sedih, takut, capek, sakit, lapar |
| `sosial` | toska | permintaan tolong, penutup | tolong, selesai |
| `benda` | netral | benda dan tempat | toilet |

Pemetaan ini mengikuti pola mockup (saya biru, sebagian besar kartu hijau, tolong toska). Perbedaannya, semua kartu perasaan menjadi oranye, sehingga tab Perasaan seluruhnya oranye. **Diputuskan: opsi A** (keputusan 14). Kode warna dan uji kontras dibuat di tema aplikasi (03C-4).

### 14.3 Kategori dan urutan

- `card_categories`: `kebutuhan` (1), `kegiatan` (2), `perasaan` (3).
- Urutan kartu dalam tab = `card_category_links.sort_order`.
- Tab "Semua" = semua kartu `word` aktif tanpa duplikat, diurutkan `communication_cards.sort_order`. Sembilan kartu pertama mengikuti mockup.
- Kategori lama di kode (Makan, Minum, Emosi, Aktivitas, Sekolah, Bantuan) diganti saat 03C-4.

### 14.4 Kata pembuka

- `saya`, `mau`, `merasa` adalah kartu `card_type = 'starter'`. Mereka tidak tampil di grid dan tidak ditautkan ke kategori.
- `starter_sequences` menyimpan susunan kartu untuk setiap pembuka: `mau` = "saya mau", `merasa` = "saya merasa". Pembuka `none` berarti tanpa pembuka.
- Setiap kategori punya pembuka bawaan (`card_categories.default_starter`), sesuai mockup:
  - Kebutuhan dan Kegiatan: `mau` ("saya mau");
  - Perasaan: `merasa` ("saya merasa").
- **Pengganti per kartu (perbaikan 03C-1, keputusan 21).** Pembuka per kategori saja menghasilkan "saya mau lapar" atau "saya mau tolong". Karena itu setiap kartu punya `starter_override`:
  - null: ikut pembuka kategori;
  - `mau` atau `merasa`: kartu selalu memakai pembuka itu;
  - `none`: kartu diucapkan tanpa pembuka.
- Pembuka efektif:
  - di tab kategori: `starter_override` kartu; bila null, `default_starter` kategori tab itu;
  - di tab "Semua": `starter_override` kartu; bila null, `default_starter` kategori pertama kartu itu (urut `card_categories.sort_order`);
  - strip kosong di tab "Semua" menampilkan "saya mau" (keputusan 15).
- Perilaku aplikasi (03C-4): strip menampilkan pembuka bawaan tab. Saat kartu **pertama** dipilih, pembuka diganti dengan pembuka efektif kartu itu. Kartu berikutnya tidak mengubah pembuka (keputusan 24).
- **Catatan UI untuk 03C-4 (keputusan 24):**
  - pembuka di strip harus bisa dihapus, sama seperti kartu lain;
  - pembuka tidak boleh muncul dobel. Bila anak memilih kartu `saya`, `mau`, atau `merasa` sendiri, pembuka otomatis tidak ditambahkan lagi. Contoh yang harus dicegah: "saya mau saya mau makan".
  - Aturan ini dikerjakan di aplikasi; database tidak berubah.
- Ungkapan cepat (`phrase`) selalu `none` (dipaksa constraint). Kartu `starter` tidak punya pengganti.
- Semua kartu seed sudah diperiksa: lapar dan sakit → `merasa`; tolong dan selesai → `none`; toilet diucapkan "ke toilet" (`DATABASE_SEED_PLAN.md` bagian 3). Dapat dicek ulang di database dengan `supabase/verification/seed_checks.sql`.
- Pembuka per anak (mis. anak yang belum memakai "saya mau") ditunda ke v2, bersama `child_card_settings`.

### 14.5 Ungkapan cepat dan saran

- **Ungkapan cepat** ("Bantuan ungkapan" di mockup) adalah kartu `card_type = 'phrase'` dengan `spoken_text` berisi kalimat utuh. Mereka ditautkan ke kategori seperti kartu biasa, tetapi tampil di baris ungkapan, bukan di grid. Isinya dikelola operator/pendamping, bukan dibuat AI.
- **Saran** ("Saran AI • Waktu makan", "Saran AI • Jadwal siang") **tidak disimpan**. Saran dihitung di aplikasi dari jadwal aktif (`schedules.card_id`) dan hanya muncul bila `child_profiles.ai_suggestions_enabled = true`. Aturan saran yang lebih kaya (mis. kartu terkait per aktivitas) dirancang di tahap AI (09).
- Teks di mockup ("AI hanya memberi saran … tidak menebak perasaan") sejalan dengan arahan #10.

### 14.6 Keputusan (dijawab 2026-12-19)

| # | Pertanyaan | Jawaban |
|---|---|---|
| 1 | Warna kartu: (A) mengikuti fungsi kata seperti tabel 14.2, sehingga semua perasaan oranye; atau (B) warna mockup dipertahankan tetapi dikunci per kartu | **A** |
| 2 | Kata pembuka di tab "Semua" = "saya mau"? | **Ya** |
| 3 | `toilet` dan `selesai` hanya muncul di "Semua" dan saran. Masuk kategori apa? | **toilet → Kebutuhan; selesai → Kebutuhan dan Kegiatan** |
| 4 | `berpakaian` (Kegiatan) dan `ganti baju` (Kebutuhan) bermakna hampir sama. Pertahankan keduanya? | **Tetap dua kartu** |
| 5 | `BAB` diucapkan sebagai "buang air besar"? | **Ya** |
| 6 | Status jadwal disimpan di v1 tetapi baru muncul di Riwayat pada v2 (bagian 6.4)? | **Ya** |

Keputusan tambahan: koneksi read-only Singapore dilepas sebelum ada data asli (keputusan 20), pembuka per kartu (keputusan 21), dan keputusan 22–25 dari 03C-1 lanjutan (bagian 12).

Daftar kartu awal: `docs/DATABASE_SEED_PLAN.md`.
