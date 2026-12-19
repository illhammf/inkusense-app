# InkuSense — ERD (usulan)

Terakhir diperbarui: 2026-12-19 (Tahap 03C-1). Sesuai migration di `supabase/migrations/`, yang **belum diterapkan**. Detail kolom dan alasan: [DATABASE_DESIGN.md](DATABASE_DESIGN.md) bagian 6, 13, 14.

Perubahan sejak 03A:
- `birth_year` dihapus (V-23).
- Satu `owner` per anak (V-01).
- Kartu dapat masuk beberapa kategori lewat `card_category_links`.
- Ditambah `color_role`.
- 03C-1: `category_starters` diganti `starter_sequences`; ditambah `card_categories.default_starter` dan `communication_cards.starter_override` (pembuka per kartu).
- `schedules` dan `schedule_completions` pindah ke v1.

## 1. v1 — akun, anak, dan riwayat

```mermaid
erDiagram
    auth_users ||--|| profiles : "punya"
    auth_users ||--o{ kontak_pendamping : "menyimpan"
    auth_users ||--o| app_operators : "dapat menjadi"
    auth_users ||--o{ child_caregivers : "mendampingi"
    child_profiles ||--|{ child_caregivers : "didampingi"
    child_profiles ||--o{ communication_events : "berkomunikasi"
    child_profiles ||--o{ quiz_attempts : "mengerjakan"
    child_profiles ||--o{ schedules : "punya jadwal"
    schedules ||--o{ schedule_completions : "status per tanggal"
    auth_users |o--o{ communication_events : "mencatat"
    auth_users |o--o{ quiz_attempts : "mencatat"
    auth_users |o--o{ schedules : "membuat"

    profiles {
        uuid id PK "FK auth.users"
        text full_name
        text phone
    }
    kontak_pendamping {
        uuid id PK
        uuid user_id FK
        text nama
        text nomor_telepon
        text hubungan
    }
    app_operators {
        uuid user_id PK "FK auth.users"
    }
    child_profiles {
        uuid id PK
        text display_name
        numeric tts_rate
        boolean ai_suggestions_enabled
    }
    child_caregivers {
        uuid child_id PK "FK"
        uuid user_id PK "FK"
        text role "satu owner per anak"
    }
    communication_events {
        uuid id PK
        uuid child_id FK
        uuid recorded_by FK
        text kind
        text text_content
        text sign_mode
        timestamptz occurred_at
    }
    quiz_attempts {
        uuid id PK
        uuid child_id FK
        uuid recorded_by FK
        smallint score
        smallint total_questions
        timestamptz occurred_at
    }
    schedules {
        uuid id PK
        uuid child_id FK
        uuid card_id FK
        text title
        date start_date
        time time_of_day
        text timezone
        text repeat_rule
    }
    schedule_completions {
        uuid schedule_id PK "FK"
        date occurrence_date PK
        text status
    }
```

## 2. v1 — kartu komunikasi

```mermaid
erDiagram
    card_categories ||--o{ card_category_links : "berisi"
    communication_cards ||--o{ card_category_links : "masuk ke"
    communication_cards ||--o{ starter_sequences : "menyusun pembuka"
    child_profiles |o--o{ communication_cards : "memiliki kartu pribadi"
    communication_cards |o--o{ schedules : "menggambarkan"

    card_categories {
        uuid id PK
        text slug UK
        text name
        text default_starter "mau, merasa, none"
        int sort_order
        boolean is_active
    }
    communication_cards {
        uuid id PK
        uuid owner_child_id FK "null = global"
        text card_type "word, phrase, starter"
        text label
        text spoken_text
        text starter_override "null = ikut kategori"
        text color_role
        text image_path
        text icon_name
        int sort_order
        boolean is_active
    }
    card_category_links {
        uuid card_id PK "FK"
        uuid category_id PK "FK"
        int sort_order
    }
    starter_sequences {
        text starter_key PK "mau, merasa"
        smallint position PK
        uuid card_id FK
    }
```

## 3. v1 — konten referensi (tanpa relasi)

```mermaid
erDiagram
    ingatku_data {
        bigint id PK
        text kategori
        text nama_objek
        text gambar_url
        text pertanyaan
        text jawaban_benar
    }
    tutorial_isyaratku_data {
        bigint id PK
        text tipe_isyarat
        text judul
        text image_url
    }
    isyaratku_kamus {
        bigint id PK
        text kata UK
    }
```

## 4. Tambahan v2

```mermaid
erDiagram
    child_profiles ||--o{ child_card_settings : "menyesuaikan"
    communication_cards ||--o{ child_card_settings : "disesuaikan"
    communication_events ||--o{ communication_event_cards : "tersusun dari"
    communication_cards |o--o{ communication_event_cards : "dipakai"
    child_profiles ||--o{ caregiver_invitations : "mengundang"

    child_card_settings {
        uuid child_id PK "FK"
        uuid card_id PK "FK"
        boolean is_hidden
        int sort_order
    }
    communication_event_cards {
        uuid event_id PK "FK"
        int position PK
        uuid card_id FK
        text label
    }
    caregiver_invitations {
        uuid id PK
        uuid child_id FK
        text role
        text code_hash UK
        timestamptz expires_at
        timestamptz used_at
    }
```

## 5. Kardinalitas dan alasan

| Relasi | Kardinalitas | Alasan | Saat induk dihapus |
|---|---|---|---|
| auth.users → profiles | 1 : 1 | Data akun di luar schema Auth | cascade |
| auth.users ↔ child_profiles | N : M lewat `child_caregivers` | Satu pendamping banyak anak; satu anak banyak pendamping, tepat satu di antaranya `owner` | relasi cascade; anak diatur `purge_owned_children` |
| child_profiles → communication_events, quiz_attempts, schedules | 1 : N | Data milik anak, bukan milik akun, sehingga semua pendamping melihat data yang sama | cascade |
| schedules → schedule_completions | 1 : N | Satu status per jadwal per tanggal | cascade |
| auth.users → events/attempts/cards/schedules (pencatat) | 0..1 : N | Atribusi, bukan kepemilikan | set null |
| communication_cards ↔ card_categories | N : M lewat `card_category_links` | Kartu yang sama tampil di beberapa tab (makan, mandi, sikat gigi, istirahat, sakit, selesai), dengan urutan sendiri per tab | link cascade dari kartu; kategori restrict |
| starter_sequences → communication_cards | N : 1 | Susunan kartu pembuka `mau` ("saya mau") dan `merasa` ("saya merasa"). Kategori dan kartu hanya menyimpan kunci pembuka (`default_starter`, `starter_override`) | kartu restrict |
| communication_cards → schedules | 0..1 : N | Gambar aktivitas dan sumber saran | set null |
| child_profiles → communication_cards | 0..1 : N | Null = kartu global; terisi = kartu pribadi | cascade |
| auth.users → kontak_pendamping | 1 : N | Mengikuti perilaku aplikasi sekarang | cascade |
