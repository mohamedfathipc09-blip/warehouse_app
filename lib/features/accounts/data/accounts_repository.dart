import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/constants.dart';
import '../../../core/firebase_setup.dart';
import '../../../core/utils/username.dart';
import '../../auth/domain/app_user.dart';

class AccountFailure implements Exception {
  const AccountFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Admin-only account management, fully client side (no Cloud Functions):
///  * New Auth accounts are created through a SECOND Firebase app, so the admin
///    stays signed in.
///  * A client cannot delete another user's Auth record or change their
///    password. So "delete" removes the profile (the account can no longer log
///    in) and "reset password" creates a fresh Auth account (email variant
///    `name+2@company.local`) and moves the profile to it. The old Auth records
///    stay behind unusable; you can purge them from the Firebase console.
class AccountsRepository {
  AccountsRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection(Collections.users);
  CollectionReference<Map<String, dynamic>> get _names =>
      _db.collection(Collections.usernames);

  Stream<List<AppUser>> watchUsers() => _users.snapshots().map((s) {
        final l = s.docs.map((d) => AppUser.fromMap(d.id, d.data())).toList();
        l.sort((a, b) {
          if (a.isAdmin != b.isAdmin) return a.isAdmin ? -1 : 1;
          return a.name.compareTo(b.name);
        });
        return l;
      });

  /// Creates the Auth account on the secondary app, returns (uid, email).
  Future<(String, String)> _createAuth(String username, String password) async {
    final auth = await secondaryAuth();
    for (var v = 1; v <= 40; v++) {
      final email = v == 1
          ? usernameToEmail(username)
          : '${normalizeUsername(username)}+$v@$kFakeEmailDomain';
      try {
        final c = await auth.createUserWithEmailAndPassword(
            email: email, password: password);
        final uid = c.user!.uid;
        await auth.signOut();
        return (uid, email);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'email-already-in-use') continue;
        if (e.code == 'weak-password') {
          throw const AccountFailure('كلمة السر ضعيفة. 6 حروف على الأقل.');
        }
        throw AccountFailure('تعذر إنشاء الحساب (${e.code}).');
      }
    }
    throw const AccountFailure('تعذر إنشاء الحساب. جرب اسم مستخدم تاني.');
  }

  Future<void> createTechnician({
    required String name,
    required String username,
    required String password,
    required List<String> trades,
    required bool canAdd,
    required bool canRemove,
    String role = Roles.technician,
  }) async {
    final u = normalizeUsername(username);
    try {
      if ((await _names.doc(u).get()).exists) {
        throw const AccountFailure('اسم المستخدم ده مستخدم قبل كده.');
      }
      final (uid, email) = await _createAuth(u, password);
      final batch = _db.batch();
      batch.set(_users.doc(uid), {
        'name': name.trim(),
        'username': u,
        'role': role,
        'trades': trades,
        'canAdd': canAdd,
        'canRemove': canRemove,
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_names.doc(u), {'uid': uid, 'authEmail': email});
      await batch.commit();
    } on FirebaseException catch (e) {
      throw AccountFailure(e.code == 'permission-denied'
          ? 'مفيش صلاحية.'
          : 'خطأ في قاعدة البيانات (${e.code}).');
    }
  }

  Future<void> updateTechnician(
    String uid, {
    required String name,
    required List<String> trades,
    required bool canAdd,
    required bool canRemove,
    required bool active,
  }) =>
      _users.doc(uid).update({
        'name': name.trim(),
        'trades': trades,
        'canAdd': canAdd,
        'canRemove': canRemove,
        'active': active,
      });

  Future<void> deleteTechnician(AppUser u) async {
    final batch = _db.batch();
    batch.delete(_users.doc(u.uid));
    batch.delete(_names.doc(u.username));
    await batch.commit();
  }

  /// Gives the technician a new password (see class comment).
  Future<void> resetPassword(AppUser u, String newPassword) async {
    try {
      final oldSnap = await _users.doc(u.uid).get();
      final data = oldSnap.data();
      if (data == null) throw const AccountFailure('الحساب مش موجود.');
      // Skip variant 1 when it is already taken (it always is for existing users).
      final (uid, email) = await _createAuth(u.username, newPassword);
      final batch = _db.batch();
      batch.set(_users.doc(uid), data);
      batch.delete(_users.doc(u.uid));
      batch.set(_names.doc(u.username), {'uid': uid, 'authEmail': email});
      await batch.commit();
    } on FirebaseException catch (e) {
      throw AccountFailure('خطأ في قاعدة البيانات (${e.code}).');
    }
  }
}
