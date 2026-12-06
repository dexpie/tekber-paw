# PawMap

Proyek Flutter Android untuk tugas Teknologi Berkembang Kelompok 4. PawMap dirancang untuk mencatat penampakan kucing dan menampilkan riwayat lokasi serta waktu penampakannya dalam satu profil.

## Menjalankan PawMap untuk demo

Aplikasi PawMap untuk demo berada di folder `app/`. Ikuti [panduan konfigurasi demo](app/README-WEEK13.md) untuk menyiapkan `app/config/course.local.json` dengan konfigurasi Supabase proyek tugas.

```sh
cd app
flutter pub get
flutter build apk --debug --dart-define-from-file=config/course.local.json
```

APK tersedia di `app/build/app/outputs/flutter-apk/app-debug.apk`.

## Menjalankan prototipe awal

Gunakan Flutter 3.38.5 dengan Dart 3.10.4, Android SDK, dan emulator atau perangkat Android yang terhubung.

```sh
flutter pub get
flutter run
```

Titik masuk aplikasi ada di `lib/main.dart`. Commit awal menyiapkan proyek Android dan layar pembuka sederhana yang menampilkan nama PawMap.
