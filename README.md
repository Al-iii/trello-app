# PROCODE Trello

Aplikasi Flutter untuk mengelola project dan task ala Trello: daftar project,
papan status (To Do / In Progress / Done), detail task, inbox task tanpa
project, dan undangan anggota. Data diambil dari API `https://trelloapp.id/api`
dan disimpan sementara di perangkat agar tetap bisa dibuka saat offline.

## Menjalankan

```powershell
flutter pub get
flutter run
```

## Pemeriksaan

```powershell
flutter analyze
flutter test
```

Setiap push ke `main` dan setiap pull request dicek otomatis oleh GitHub
Actions (`.github/workflows/flutter.yml`): format, analyze, dan test.

## Struktur `lib/`

| Folder / file | Isi |
|---|---|
| `main.dart` | Titik masuk aplikasi |
| `procode_app.dart` | Tema aplikasi dan penggabungan file (`part`) |
| `core/` | Alamat API, warna, HTTP client |
| `models/` | `CardItem` (task) dan `UserProfile` |
| `services/api_session.dart` | `ApiSession`: token login dan header request |
| `services/auth_api.dart` | `AuthApi`: login, daftar, logout, profil aktif |
| `services/project_api.dart` | `ProjectApi`: project, anggota, profil pengguna |
| `services/task_api.dart` | `TaskApi`: task dan sinkronisasi card |
| `services/local_cache.dart` | `LocalCache`: cache SharedPreferences per akun |
| `pages/` | Login, daftar, papan, detail task, profil |
| `pages/boards_page.dart` + `pages/boards/` | Halaman daftar project, dipecah menjadi state, aksi, bagian tampilan, dan widget kecil |
| `widgets/` | Widget yang dipakai bersama |

## Penyimpanan sesi

- Android/iOS: token login disimpan di `flutter_secure_storage`.
- Web: token juga disimpan di `SharedPreferences` (localStorage), karena secure
  storage di browser tidak selalu persisten.

## Manual book

Skrip di `tools/` membuat manual book (.docx/.pdf) beserta tangkapan layarnya.
Hasil render dan profil browser yang dipakai skrip tersebut tidak dilacak git
(lihat `.gitignore`).
