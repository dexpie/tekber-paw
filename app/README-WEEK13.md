# PawMap Week 13

Paket app memakai kode PawMap yang sudah ada sebagai dasar. Progres minggu ini
adalah Kontribusi Saya untuk melihat penampakan sendiri, memperbaiki
keterangan, dan menghapus entri penampakan dengan konfirmasi.

## Menjalankan demo Android

1. Siapkan proyek Supabase untuk tugas. Pada proyek baru, terapkan migrasi di
   `supabase/migrations` sekali dan sesuai urutan nama. Skema aplikasi lama
   di luar folder ini tidak diperlukan untuk proyek demo terpisah.
2. Siapkan dua akun demo yang bisa masuk. Simpan URL dan key publishable proyek
   dalam `config/course.local.json`, mengikuti `config/course.example.json`.
   Di Authentication → URL Configuration, tambahkan
   `app.pawmap.mobile.course://email-confirmed` di Redirect URLs. Tautan
   konfirmasi dari email pendaftaran akan membuka aplikasi Tekber kembali.
3. Dari direktori app jalankan `flutter pub get`, lalu
   `flutter run --dart-define-from-file=config/course.local.json`.
4. Jalankan skenario di `docs/Aturan_Akses.md` dan catat hasil aktual.

Konfigurasi Supabase bertumpu pada project tugas. Push dan pembaruan aplikasi
otomatis dinonaktifkan secara bawaan. Build Android debug menggunakan paket
`app.pawmap.mobile.course`, terpisah dari app PawMap yang sudah terpasang.
