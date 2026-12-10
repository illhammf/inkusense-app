/// Validasi form autentikasi. Mengembalikan pesan error, atau `null` bila valid.
library;

final _emailPattern = RegExp(
  r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$',
);

String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Email tidak boleh kosong';
  if (!_emailPattern.hasMatch(email)) {
    return 'Format email tidak valid (contoh: nama@gmail.com)';
  }
  return null;
}

String? validateLoginPassword(String? value) =>
    (value?.trim() ?? '').isEmpty ? 'Password tidak boleh kosong' : null;

String? validateNewPassword(String? value) {
  // Dihitung setelah trim, sama dengan nilai yang dikirim ke server.
  final password = value?.trim() ?? '';
  if (password.isEmpty) return 'Password tidak boleh kosong';
  if (password.length < 6) return 'Password minimal 6 karakter';
  return null;
}
