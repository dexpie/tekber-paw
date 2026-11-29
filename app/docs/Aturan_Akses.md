# Aturan akses penampakan

Satu baris `cats` dapat memiliki banyak baris `sightings`. Kolom
`sightings.cat_id` merujuk ke `cats.id`. Kolom `sightings.reported_by`
menyimpan ID akun pelapor dari `auth.users`. Setiap penampakan memiliki ID
sendiri, sehingga menghapusnya tidak menghapus profil kucing.

| Tindakan | Aturan |
| --- | --- |
| Baca jurnal | Penampakan publik boleh dibaca dari profil kucing. |
| Tambah | Akun aktif membuat penampakan dengan dirinya sebagai pelapor. |
| Ubah | Kebijakan yang sudah ada membatasi perubahan ke pemilik. Layar Week 13 mengubah keterangan. |
| Hapus | Migrasi Week 13 memberi izin DELETE ke role authenticated, dengan RLS yang hanya mengizinkan pemilik baris. |

## Pengecekan dua akun

Gunakan Supabase dan akun khusus tugas. Buat dua penampakan tanpa foto untuk
satu kucing dari akun A dan B. Pastikan jurnal publik membaca keduanya, daftar
akun A hanya memuat laporan A, dan daftar akun B hanya memuat laporan B.
Dengan sesi akun B, coba ubah atau hapus ID laporan A lewat klien biasa.
Tidak boleh ada baris yang berubah. Dengan akun A, edit keterangan dan hapus
laporan A. Buka kembali jurnal untuk memastikan profil kucing dan laporan B
masih ada.

Hasil perangkat dan akses per akun diisi setelah demo. Aksi hapus pada paket
ini menghapus baris penampakan dari database. Berkas foto lama di Storage tidak
dibersihkan oleh aksi tersebut.
