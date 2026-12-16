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

## Struktur `lib/`

| Folder / file | Isi |
|---|---|
| `main.dart` | Titik masuk aplikasi |
| `procode_app.dart` | Tema aplikasi dan penggabungan file (`part`) |
| `core/` | Alamat API, warna, HTTP client |
| `models/` | `CardItem` (task) dan `UserProfile` |
| `services/auth_service.dart` | Semua request ke API dan cache lokal |
| `pages/` | Login, daftar, daftar project, papan, detail task, profil |
| `widgets/` | Widget yang dipakai bersama |

## Penyimpanan sesi

- Android/iOS: token login disimpan di `flutter_secure_storage`.
- Web: token juga disimpan di `SharedPreferences` (localStorage), karena secure
  storage di browser tidak selalu persisten.

## Manual book

Skrip di `tools/` membuat manual book (.docx/.pdf) beserta tangkapan layarnya.
Hasil render dan profil browser yang dipakai skrip tersebut tidak dilacak git
(lihat `.gitignore`).
