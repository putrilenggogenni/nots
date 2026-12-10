# NOTS

> **Tangkap info tugas, atur jadwal, fokus kuliah.**
> NOTS membantu mahasiswa mencatat tenggat dari teks, foto, atau suara, lalu mengelola tugas dan jadwalnya.

![Flutter](https://img.shields.io/badge/Flutter-cross--platform-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13.7%2B-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Auth%20%2B%20PostgreSQL-3FCF8E?logo=supabase&logoColor=white)
![Status](https://img.shields.io/badge/status-final%20project-2ea44f)

---

## Tentang NOTS

Info tugas, kuis, praktikum, dan ujian bisa datang dari chat, foto, atau penjelasan lisan. NOTS menyediakan satu tempat untuk menangkap informasi tersebut, meninjau detail tenggatnya, dan mengelola tugas berdasarkan mata kuliah.

## Fitur aplikasi

- Daftar, masuk, dan pemulihan kata sandi dengan Supabase Auth.
- Tangkap tugas melalui teks, foto (OCR), atau suara (speech-to-text).
- Periksa dan sunting judul, mata kuliah, serta tenggat sebelum menyimpan tugas.
- Kelola mata kuliah dan tugas, termasuk pencarian, filter, dan status selesai.
- Pilih jadwal pengingat dan simpan datanya di Supabase. **Aplikasi saat ini belum menjadwalkan atau mengirim notifikasi perangkat.**
- Kelola nama profil yang terhubung ke ID pengguna Supabase Auth.

## Teknologi

| Bagian | Teknologi |
|---|---|
| Aplikasi | Flutter dan Dart |
| Autentikasi (sudah terhubung) | Supabase Auth |
| Database | Supabase PostgreSQL |
| UI | `material_ui`, `google_fonts`, `flutter_svg` |
| Input dan ekstraksi | `image_picker`, Google ML Kit Text Recognition, Tesseract.js (web), `speech_to_text` |
| Integrasi backend | `supabase_flutter` |
| Desain dan kolaborasi | Figma, GitHub |

Data aplikasi disimpan di empat tabel: `profiles`, `courses`, `tasks`, dan `reminders`. Tabel `profiles` menyimpan data profil seperti nama tampilan dan menggunakan ID yang sama dengan pengguna Supabase Auth.

## Menjalankan di lokal

### Yang perlu disiapkan

- Flutter SDK dengan Dart **3.13.7 atau lebih baru**
- Proyek Supabase untuk autentikasi dan penyimpanan data aplikasi
- Android Studio, atau perangkat/emulator yang didukung Flutter

### Langkah-langkah

```powershell
# Clone repository, lalu masuk ke folder project
git clone https://github.com/putrilenggogenni/nots
cd nots

# Ambil dependensi
flutter pub get

# Buat konfigurasi lokal Supabase (cukup sekali per komputer)
Copy-Item env.example.json env.json
# Edit env.json dan isi URL serta publishable key dari project Supabase
```

Siapkan tabel `profiles`, `courses`, `tasks`, dan `reminders` di proyek Supabase sesuai kolom yang digunakan aplikasi. Repository ini belum menyertakan skrip pembuatan skema tabel. Setelah tabel tersedia, jalankan `supabase/profiles.sql` untuk membuat profil saat signup dan mengisi profil pengguna yang sudah ada. Script ini mengasumsikan tabel `profiles` memiliki kolom `id` dan `name`; kolom wajib lain harus memiliki default atau ditambahkan ke script. Terakhir, jalankan `supabase/policies.sql` untuk mengaktifkan Row Level Security.

Di VS Code, pilih perangkat di status bar lalu tekan **F5** atau **Run > Start Debugging**. Konfigurasi project otomatis memuat `env.json`.

Alternatif dari terminal:

```powershell
flutter run --dart-define-from-file=env.json
```

`env.json` tidak disimpan di Git. Jangan masukkan `service_role` key; aplikasi hanya boleh menggunakan publishable/anon key.

## Struktur proyek

```text
lib/
├── core/
│   ├── theme.dart
│   └── widgets/
├── features/
│   ├── auth/       # autentikasi
│   ├── capture/    # input teks, foto, suara, dan konfirmasi
│   ├── courses/    # pengelolaan mata kuliah
│   ├── reminders/  # beranda, detail tugas, dan jadwal pengingat
│   ├── settings/   # profil dan pengaturan
│   └── tasks/      # model dan repository tugas
└── main.dart
assets/
└── images/
supabase/
├── policies.sql
└── profiles.sql
```

## Tekber Kelompok 1 - NOTS

| Nama | NRP |
|---|---|
| Mazaya Zharfani Erfindri | 5026241138 |
| Putri Lenggo Genni | 5026241040 |
| Romanna Tiolin Pangaribuan | 5026241024 |
| Eka Destriana Putri | 5026241164 |
| Arya Khairy Byan Setijono | 5026241154 |
| Muhammad Sahril | 5026231220 |

## Lisensi

Proyek ini dibuat untuk keperluan akademik. Hak atas karya ada pada para anggota tim.
