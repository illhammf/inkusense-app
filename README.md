# InkuSense

Aplikasi Augmentative and Alternative Communication (AAC) berbasis Flutter untuk Android. Dokumentasi proyek ada di [docs/](docs/).

## Konfigurasi backend (Supabase)

### 1. Buat file `.env`

Langkah ini **wajib** setelah clone, walaupun belum punya kredensial. `.env` terdaftar sebagai asset Flutter, sehingga build gagal (`No file or variants found for asset: .env`) bila file ini tidak ada.

```bash
cp .env.example .env
```

### 2. Isi URL dan anon/publishable key

Ambil dari dashboard Supabase (Project Settings → API), lalu isi di `.env`:

| Variabel | Isi |
|---|---|
| `SUPABASE_URL` | URL project, diawali `https://` |
| `SUPABASE_ANON_KEY` | anon key atau publishable key |
| `GOOGLE_WEB_CLIENT_ID` | opsional, untuk Google Sign-In |
| `GOOGLE_IOS_CLIENT_ID` | opsional, khusus iOS (belum dipakai kode) |

`http://` hanya diterima untuk server lokal (`localhost`, `127.0.0.1`, `10.0.2.2`).

### 3. Pasang dependency dan jalankan

```bash
flutter pub get
flutter run
```

Nilai `.env` dibaca saat aplikasi dibundel. Setelah mengubahnya, hentikan lalu jalankan ulang aplikasi; hot reload tidak cukup.

Log `Supabase berhasil diinisialisasi.` berarti konfigurasi diterima. Ini **belum** membuktikan server dapat dijangkau atau key-nya benar; uji dengan register atau login.

## Mode offline

Aplikasi masuk mode offline bila `.env` kosong, formatnya salah, berisi secret key, atau inisialisasi gagal. Log menampilkan `Mode offline aktif: <alasan>` tanpa mencetak nilai.

Saat ini aplikasi terbuka sampai layar login, dan login menampilkan pesan bahwa layanan belum tersedia. Fitur di balik login belum bisa dipakai tanpa backend.

## Keamanan kredensial

- `.env` sudah di-ignore Git. Yang boleh di-commit hanya `.env.example` (tanpa nilai).
- Isi `.env` **ikut masuk ke dalam APK** dan bisa dibaca siapa pun yang memegang APK. Hanya pakai anon/publishable key, dan aktifkan Row Level Security di semua tabel.
- **Jangan pernah** memasukkan `service_role` atau secret key. Aplikasi menolak memakainya, tetapi penolakan itu tidak mencegah nilainya ikut terbundel. Bila terlanjur, segera ganti (rotate) key tersebut.
- Jangan kirim kredensial lewat chat, issue, atau screenshot.

## Test

```bash
flutter test
flutter analyze
```
