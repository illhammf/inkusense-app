# InkuSense — Desain Database (Tahap 03A)

Terakhir diperbarui: 2026-12-10. **Status: USULAN, menunggu persetujuan.** Belum ada SQL yang dijalankan, belum ada migration.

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

| Item | Status |
|---|---|
| Project Supabase, region Singapore, Nano, Healthy | Dilaporkan pemilik, tidak diverifikasi |
| Schema `public` tanpa tabel/view aplikasi | Dilaporkan pemilik (Table Editor) |
| Functions, triggers, extensions, policies, schema lain | **[?]** belum diperiksa |
| Storage bucket, pengaturan Auth (provider, confirm email) | **[?]** belum diperiksa |
| Default grant Data API untuk tabel baru | **[?]** belum diperiksa; desain menulis grant secara eksplisit |

Query pemeriksaan read-only ada di `DATABASE_IMPLEMENTATION_PLAN.md` langkah 0.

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
| JadwalKu | lokal | `schedules`, `schedule_completions` (v2) |
| Riwayat komunikasi | 6 tabel digabung di klien | `communication_events` |

## 4. Pendekatan yang dipertimbangkan

| | Pendekatan | Kelebihan | Kekurangan |
|---|---|---|---|
| A | Tiru persis 13 tabel yang dipanggil kode | Aplikasi jalan tanpa ubah kode | Tanpa profil anak; enam tabel riwayat kembar; kolom palsu; migrasi data di kemudian hari |
| B | Rancang ulang total dengan nama baru | Paling bersih | Semua service harus diubah, termasuk yang sudah baik |
| **C (disarankan)** | Skema bersih berbasis profil anak; **pertahankan** tabel lama yang sudah baik (`profiles`, `kontak_pendamping`, `ingatku_data`, `tutorial_isyaratku_data`, `isyaratku_kamus`); ganti `riwayat_*` dan `simbolku_data` | Memenuhi arahan dosen tanpa menulis ulang yang tidak perlu; database kosong sehingga tidak ada data yang dimigrasi | `riwayat_service`, `simbolku_service`, `profile_service`, dan `isyaratku_provider` harus diubah sebelum fitur riwayat/simbol berfungsi |

## 5. Daftar tabel

**v1** (dibutuhkan agar fitur yang ada berjalan dengan model anak):

| Tabel | Mengapa perlu |
|---|---|
| `profiles` | Dipakai kode; data akun |
| `kontak_pendamping` | Dipakai kode |
| `child_profiles` | Arahan #8, #9; subjek semua data anak |
| `child_caregivers` | Banyak anak ↔ banyak pendamping |
| `communication_events` | Pengganti 4 tabel riwayat komunikasi |
| `quiz_attempts` | Skor IngatKu (bukan komunikasi) |
| `card_categories`, `communication_cards` | Pengganti `simbolku_data`; konten global + per anak |
| `ingatku_data`, `tutorial_isyaratku_data`, `isyaratku_kamus` | Dipakai kode; konten referensi |
| `app_operators` | Menentukan siapa boleh mengubah konten global |

**v2** (dibuat saat fiturnya dibangun): `schedules`, `schedule_completions`, `child_card_settings`, `communication_event_cards`, `caregiver_invitations`.

**Tidak dibuat:** `riwayat_*`, `riwayat_aktivitas`, tabel role/permission umum (cukup `child_caregivers.role` dan `app_operators`), tabel ekspresi atau kebutuhan terpisah (cukup kategori kartu), tabel saran AI, tabel preferensi akun (belum ada kebutuhan), level komunikasi (belum didefinisikan produk).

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
| birth_year | smallint | null; check 1900–2100 |
| tts_rate | numeric(3,2) | null; check 0.10–1.00 (kode memakai 0.5) |
| ai_suggestions_enabled | boolean | not null default false |
| created_at, updated_at | timestamptz | |

Sengaja **tanpa** diagnosis, tanggal lahir lengkap, atau foto (minimalkan data anak).

**`child_caregivers`**: child_id uuid FK cascade; user_id uuid FK `auth.users` cascade; role text check in (`owner`,`editor`,`viewer`); created_at. PK `(child_id, user_id)`. Index `(user_id)`. Aturan: setiap anak selalu punya ≥ 1 `owner` (trigger).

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
| created_at | timestamptz | |

Index `(child_id, occurred_at desc)`, `(recorded_by)`. Tidak ada update (riwayat tidak diubah). Tanpa batas 50.

**`quiz_attempts`**: id; child_id not null FK cascade; recorded_by (sda); score smallint not null check 0–100; total_questions smallint not null check ≥ 0 (kode sekarang mengirim 0; perketat setelah diperbaiki); occurred_at; created_at. Index `(child_id, occurred_at desc)`.

### 6.3 Konten

**`card_categories`**: id; slug text unique not null; name text not null; sort_order int not null default 0; is_active boolean not null default true; created_at; updated_at. "Semua" bukan baris, hanya tampilan.

**`communication_cards`**

| Kolom | Tipe | Aturan |
|---|---|---|
| id | uuid PK | |
| category_id | uuid | not null FK `card_categories` **restrict** |
| owner_child_id | uuid | null = kartu global; FK `child_profiles` cascade |
| label | text | not null, ≤ 60 |
| spoken_text | text | null = ucapkan label |
| card_type | text | `word` / `phrase` (ungkapan cepat di mockup), default `word` |
| image_path | text | null; lokasi di Storage |
| icon_name | text | null; fallback ikon yang sudah didukung `SimbolModel` |
| sort_order | int | not null default 0 |
| is_active | boolean | not null default true |
| created_by | uuid | FK `auth.users` set null |
| created_at, updated_at | timestamptz | |

Index `(category_id)`, `(owner_child_id, sort_order)`.

**`ingatku_data`**: id bigint identity PK; kategori, nama_objek, deskripsi text not null; cara_penggunaan text null; gambar_url, pertanyaan, pilihan_a–pilihan_d, jawaban_benar text not null; check `jawaban_benar in (pilihan_a, pilihan_b, pilihan_c, pilihan_d)` (kuis membandingkan teks) ; created_at; updated_at.

**`tutorial_isyaratku_data`**: id bigint identity PK (kode mewajibkan int); tipe_isyarat text check in (`SIBI`,`BISINDO`); judul text not null; image_url text null. Index `(tipe_isyarat, id)`.

**`isyaratku_kamus`**: id bigint identity PK; kata text not null unique.

### 6.4 v2

- **`schedules`**: id; child_id FK cascade; card_id FK `communication_cards` set null (gambar aktivitas); title text not null; start_date date; time_of_day time; timezone text not null default `Asia/Jakarta`; repeat_rule `none`/`daily`/`weekly` (pemetaan dari Tidak/Harian/Mingguan); is_active; created_by; timestamps. Urutan aktivitas = `time_of_day`. Index `(child_id, start_date)`.
- **`schedule_completions`**: PK `(schedule_id, occurrence_date)`; status `done`/`skipped`; recorded_by; recorded_at. Menggantikan `hiddenDates`.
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
| `handle_new_user` | trigger `after insert` di `auth.users`, SECURITY DEFINER | Buat baris `profiles` dari `full_name` metadata. Harus sesederhana mungkin: error di sini menggagalkan pendaftaran |
| `create_child_profile(display_name, birth_year)` | RPC SECURITY DEFINER | Buat anak + relasi `owner` dalam satu transaksi. Menolak anonymous |
| `accept_caregiver_invitation(code)` | RPC SECURITY DEFINER (v2) | Validasi hash, masa berlaku, sekali pakai |
| `set_updated_at` | trigger | |
| `protect_last_owner` | trigger di `child_caregivers` | Tolak hapus/turunkan `owner` terakhir selama anaknya masih ada |
| `purge_owned_children` | trigger `before delete` di `auth.users`, SECURITY DEFINER | Hapus anak yang pendampingnya hanya pengguna ini |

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

## 12. Keputusan yang dibutuhkan

| # | Pertanyaan | Saran |
|---|---|---|
| 1 | Riwayat **wajib** terikat profil anak (aplikasi meminta membuat profil sebelum menyimpan)? | Ya |
| 2 | Apakah mockup "TemanBicara AAC" target resmi (nama, kategori Kebutuhan/Kegiatan/Perasaan)? | Konfirmasi; skema mendukung keduanya |
| 3 | Log "Menambah Jadwal" tidak lagi dibuat, dan riwayat JadwalKu baru muncul lagi di v2. Setuju? | Setuju |
| 4 | Undang pendamping kedua: perlu di v1? | Tidak, v2 |
| 5 | Kontak pendamping tetap per akun, bukan per anak? | Tetap per akun |
| 6 | Siapa operator pertama, dan dari mana gambar/teks konten awal? | Anda sebagai operator; sumber gambar harus berlisensi |
| 7 | Tamu: hanya membaca konten, tanpa data cloud? | Ya |
