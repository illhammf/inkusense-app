# InkuSense — Konteks Proyek

Terakhir diperbarui: 2026-12-10 (Tahap 00, audit)

## 0. Aturan kontinuitas

Setiap sesi baru, baca berurutan: `PROJECT_CONTEXT.md` → `IMPLEMENTATION_ROADMAP.md` → `TECHNICAL_ARCHITECTURE.md` → `DEVELOPMENT_LOG.md` → `KNOWN_ISSUES.md`. Jangan mengulang pekerjaan berstatus COMPLETED. Setelah setiap pekerjaan, perbarui dokumen terkait dan `DEVELOPMENT_LOG.md`.

## 1. Deskripsi

InkuSense adalah aplikasi Augmentative and Alternative Communication (AAC) berbasis Flutter untuk membantu anak berkomunikasi melalui gambar, simbol, suara, jadwal, dan fitur pendukung lain.

| Aspek | Nilai |
|---|---|
| Platform utama | Android (folder iOS, web, desktop ada, belum diaudit) |
| Framework | Flutter 3.47.5, Dart 3.13.4 (SDK yang dipakai saat audit) |
| Backend | Supabase (Auth + PostgreSQL) |
| Penyimpanan lokal | SharedPreferences (aktif); sqflite (ada di kode, tidak dipakai) |
| Application ID | `com.inkusense.app` |
| Versi | 1.0.0+1 |

## 2. Tujuan

Membantu anak berkomunikasi dengan orang di sekitarnya.

## 3. Target pengguna

- **Anak** dengan kebutuhan komunikasi yang beragam (pengguna utama).
- **Caregiver / operator** (orang tua, guru, pendamping) yang mengelola konten.

Catatan: peran caregiver/operator **belum ada** di aplikasi (lihat H-07).

## 4. Arahan dosen

1. Fokus pada komunikasi anak dengan orang di sekitarnya.
2. Pengalaman visual menjadi prioritas.
3. Gambar/simbol mudah dikenali.
4. Grid komunikasi maksimal 3 kolom × 3 baris (9 kartu terlihat).
5. Konten lebih banyak diakses dengan scroll vertikal.
6. Gambar besar, jelas, berjarak nyaman.
7. Bahasa Indonesia.
8. Kebutuhan anak berbeda-beda; jangan menyamaratakan berdasarkan usia atau diagnosis.
9. Konten dikelola operator/caregiver.
10. AI opsional sebagai pemberi rekomendasi, bukan penentu.
11. Suara jelas dan mudah digunakan.
12. Jadwal membantu anak memahami dan menyampaikan aktivitas.
13. Login tetap diperlukan untuk mengelola riwayat dan data.
14. Disiapkan untuk pengembangan lanjut, Play Store, dan penelitian akademik.

## 5. Prinsip pengembangan

- Jangan menghapus fitur atau source code yang ada; audit dulu.
- Perubahan kecil dan terverifikasi; tanpa refactoring besar tanpa kebutuhan.
- Jangan upgrade dependency secara massal; jangan ubah Gradle/Android tanpa alasan teknis.
- Jangan membuat database baru sebelum database lama dipahami; tanpa operasi destruktif.
- Jangan menulis secret di kode, log, atau dokumentasi.
- Analisis statis bukan bukti aplikasi berjalan.

## 6. Fitur yang sudah ada

| Fitur | Fungsi | Status ringkas |
|---|---|---|
| IsyaratKu | Pengenalan alfabet isyarat SIBI/BISINDO lewat kamera → teks → suara | Sebagian; akurasi UNKNOWN |
| CaptionKu | Suara → teks (STT) | Sebagian |
| EkspresiKu | Teks → suara (TTS) | Sebagian |
| IngatKu | Materi dan kuis pengenalan benda | Sebagian; konten bergantung database |
| SimbolKu | Papan simbol AAC → kalimat → suara | Sebagian; konten bergantung database |
| JadwalKu | Jadwal harian + alarm | Sebagian; ada bug alarm |
| Autentikasi | Email, Google, Tamu | Tidak dapat dipakai (C-01) |
| Riwayat | Riwayat per fitur | Sebagian |
| Profil | Edit profil, kontak pendamping, ubah password, hapus akun | Sebagian |
| Informasi | Onboarding, BantuanKu, Informasiku, Privasi, Tentang, Credits | UI statis |

"Sebagian" = kodenya ada, tetapi belum diverifikasi saat runtime dan/atau memiliki masalah di `KNOWN_ISSUES.md`.

## 7. Batasan saat ini

- Belum ada file `.env`, skema database, migration, maupun test di repository.
- Belum ada akses dashboard Supabase.
- Tahap 00 hanya audit statis; aplikasi tidak dijalankan.

## 8. Tujuan jangka panjang

AAC yang dapat dikonfigurasi per anak, offline-first, aman untuk data anak, layak publikasi Play Store, dan dapat dipakai sebagai objek penelitian akademik.

## 9. Pertanyaan terbuka (NEEDS CONFIRMATION)

1. Apakah project Supabase lama masih ada? Komentar di `lib/services/profile_service.dart` menyebut tabel `profiles` "di database user", sehingga kemungkinan database pernah dibuat.
2. Apakah `targetSdk = 33` masih diperlukan (komentar: "khusus untuk sidang skripsi")?
3. Apakah IsyaratKu/CaptionKu termasuk ruang lingkup AAC anak, atau fitur tambahan skripsi?
4. Apakah riwayat akan dipakai sebagai data penelitian? Ini memengaruhi batas 50 data (M-03) dan kebutuhan persetujuan etik/orang tua.
