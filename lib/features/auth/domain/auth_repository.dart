import 'app_user.dart';

abstract class AuthRepository {
  /// Emits the signed-in user profile (null when signed out).
  Stream<AppUser?> watchCurrentUser();

  /// True when no admin exists yet (first run).
  Future<bool> needsFirstAdmin();

  Future<void> signIn(
      {required String username,
      required String password,
      bool remember = true});

  Future<void> createFirstAdmin({
    required String name,
    required String username,
    required String password,
  });

  Future<void> signOut();
}
