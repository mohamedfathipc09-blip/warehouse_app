import 'dart:async';

import '../../../core/constants.dart';
import '../../../core/utils/username.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

/// In-memory repository for UI previews and tests (no Firebase needed).
/// Enabled with `--dart-define=DEMO=true`. Never use in production.
class DemoAuthRepository implements AuthRepository {
  DemoAuthRepository({this.firstRun = false});
  bool firstRun;
  final _ctrl = StreamController<AppUser?>.broadcast();
  AppUser? _current;
  final Map<String, (String, AppUser)> _accounts = {};

  @override
  Stream<AppUser?> watchCurrentUser() async* {
    yield _current;
    yield* _ctrl.stream;
  }

  @override
  Future<bool> needsFirstAdmin() async => firstRun;

  @override
  Future<void> signIn(
      {required String username,
      required String password,
      bool remember = true}) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final acc = _accounts[normalizeUsername(username)];
    if (acc == null || acc.$1 != password) {
      throw const AuthFailure('اسم المستخدم أو كلمة السر غلط.');
    }
    _current = acc.$2;
    _ctrl.add(_current);
  }

  @override
  Future<void> createFirstAdmin(
      {required String name,
      required String username,
      required String password}) async {
    final u = normalizeUsername(username);
    final user = AppUser(
        uid: 'demo-admin',
        name: name,
        username: u,
        role: Roles.admin,
        canAdd: true,
        canRemove: true);
    _accounts[u] = (password, user);
    firstRun = false;
    _current = user;
    _ctrl.add(user);
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _ctrl.add(null);
  }
}
