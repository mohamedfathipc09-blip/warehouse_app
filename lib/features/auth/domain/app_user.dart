import '../../../core/constants.dart';

/// Domain model of a user document in `users/{uid}`.
class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    required this.username,
    required this.role,
    this.trades = const [],
    this.canAdd = false,
    this.canRemove = false,
    this.active = true,
  });

  final String uid;
  final String name;
  final String username;
  final String role;
  final List<String> trades;
  final bool canAdd;
  final bool canRemove;
  final bool active;

  bool get isAdmin => role == Roles.admin;
  bool get isStorekeeper => role == Roles.storekeeper;

  factory AppUser.fromMap(String uid, Map<String, dynamic> m) => AppUser(
        uid: uid,
        name: (m['name'] ?? '') as String,
        username: (m['username'] ?? '') as String,
        role: (m['role'] ?? Roles.technician) as String,
        trades: List<String>.from(m['trades'] ?? const []),
        canAdd: (m['canAdd'] ?? false) as bool,
        canRemove: (m['canRemove'] ?? false) as bool,
        active: (m['active'] ?? true) as bool,
      );
}

/// Errors with a ready-to-show Arabic message.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;
}
