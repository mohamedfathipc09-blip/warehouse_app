import '../constants.dart';

/// Turns a username into the internal fake email used by Firebase Auth.
String usernameToEmail(String username) =>
    '${normalizeUsername(username)}@$kFakeEmailDomain';

String normalizeUsername(String username) => username.trim().toLowerCase();

final _usernameRe = RegExp(r'^[a-z0-9._-]{3,30}$');

/// Returns an Arabic error message, or null when valid.
String? validateUsername(String? v) {
  final u = normalizeUsername(v ?? '');
  if (u.isEmpty) return 'اكتب اسم المستخدم';
  if (!_usernameRe.hasMatch(u)) {
    return 'اسم المستخدم من 3 لـ 30 حرف إنجليزي أو أرقام (. _ - مسموحين)';
  }
  return null;
}

String? validatePassword(String? v) {
  if (v == null || v.isEmpty) return 'اكتب كلمة السر';
  if (v.length < 6) return 'كلمة السر لازم تكون 6 حروف على الأقل';
  return null;
}
