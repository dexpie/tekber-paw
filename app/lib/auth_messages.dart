String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Isi alamat emailmu.';
  return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
      ? null
      : 'Periksa format alamat email.';
}

String authMessage(String? code) => switch (code) {
  'invalid_credentials' =>
    'Email atau kata sandi salah. Periksa kembali dan coba lagi.',
  'email_not_confirmed' =>
    'Email belum dikonfirmasi. Masukkan kode dari email untuk melanjutkan.',
  'otp_expired' || 'invalid_otp' =>
    'Kode salah atau sudah kedaluwarsa. Periksa kode atau minta kode baru.',
  'weak_password' =>
    'Kata sandi belum cukup kuat. Gunakan kata sandi yang lebih panjang.',
  'same_password' => 'Gunakan kata sandi yang berbeda dari sebelumnya.',
  'over_email_send_rate_limit' || 'over_request_rate_limit' =>
    'Terlalu banyak percobaan. Tunggu sebentar, lalu coba lagi.',
  _ => 'Permintaan belum berhasil. Periksa detail dan coba lagi.',
};

const authConnectionMessage =
    'Tidak dapat terhubung. Periksa koneksi internet dan coba lagi.';
