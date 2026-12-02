import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/constants.dart';
import '../../../core/utils/username.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._db);
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _configDoc =>
      _db.collection(Collections.config).doc(Collections.appConfigDoc);

  @override
  Stream<AppUser?> watchCurrentUser() {
    return _auth.authStateChanges().asyncExpand((fbUser) {
      if (fbUser == null) return Stream<AppUser?>.value(null);
      return _db
          .collection(Collections.users)
          .doc(fbUser.uid)
          .snapshots()
          .map<AppUser?>((snap) {
        final data = snap.data();
        if (data == null) return null; // profile not created (yet)
        final u = AppUser.fromMap(snap.id, data);
        return u.active ? u : null; // disabled accounts are treated as signed out
      });
    });
  }

  @override
  Future<bool> needsFirstAdmin() async {
    final snap = await _configDoc.get();
    return !snap.exists;
  }

  @override
  Future<void> signIn(
      {required String username,
      required String password,
      bool remember = true}) async {
    try {
      // Web: remember = keep the session across browser restarts (LOCAL);
      // otherwise the session ends when the tab/browser closes (SESSION).
      // No password is ever stored by the app.
      if (kIsWeb) {
        await _auth.setPersistence(
            remember ? Persistence.LOCAL : Persistence.SESSION);
      }
      // username -> auth email (it changes when the admin resets a password).
      final nameDoc = await _db
          .collection(Collections.usernames)
          .doc(normalizeUsername(username))
          .get();
      final email = (nameDoc.data()?['authEmail'] as String?) ??
          usernameToEmail(username);
      final cred = await _auth.signInWithEmailAndPassword(
          email: email, password: password);
      final snap =
          await _db.collection(Collections.users).doc(cred.user!.uid).get();
      final data = snap.data();
      if (data == null) {
        await _auth.signOut();
        throw const AuthFailure('الحساب ده مش متسجل في النظام. كلم المدير.');
      }
      if (data['active'] == false) {
        await _auth.signOut();
        throw const AuthFailure('الحساب ده متعطل. كلم المدير.');
      }
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_arabicAuthError(e));
    }
  }

  @override
  Future<void> createFirstAdmin({
    required String name,
    required String username,
    required String password,
  }) async {
    try {
      if (!await needsFirstAdmin()) {
        throw const AuthFailure('تم إنشاء حساب المدير قبل كده. سجل دخول.');
      }
      final u = normalizeUsername(username);
      final cred = await _auth.createUserWithEmailAndPassword(
          email: usernameToEmail(u), password: password);
      final uid = cred.user!.uid;
      // One atomic batch: the admin profile + the "setup done" marker.
      // Security rules only allow this pair while config/app does not exist.
      final batch = _db.batch();
      batch.set(_db.collection(Collections.users).doc(uid), {
        'name': name.trim(),
        'username': u,
        'role': Roles.admin,
        'trades': <String>[],
        'canAdd': true,
        'canRemove': true,
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_db.collection(Collections.usernames).doc(u), {
        'uid': uid,
        'authEmail': usernameToEmail(u),
      });
      batch.set(_configDoc, {
        'adminCreated': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_arabicAuthError(e));
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const AuthFailure(
            'مفيش صلاحية. اتأكد إنك نشرت قواعد Firestore (firebase deploy --only firestore:rules).');
      }
      throw AuthFailure('خطأ في قاعدة البيانات: ${e.code}');
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  String _arabicAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-email':
        return 'اسم المستخدم أو كلمة السر غلط.';
      case 'user-disabled':
        return 'الحساب ده متعطل. كلم المدير.';
      case 'too-many-requests':
        return 'محاولات كتير. استنى شوية وحاول تاني.';
      case 'network-request-failed':
        return 'مفيش اتصال بالإنترنت.';
      case 'email-already-in-use':
        return 'اسم المستخدم ده مستخدم قبل كده.';
      case 'weak-password':
        return 'كلمة السر ضعيفة. استخدم 6 حروف على الأقل.';
      case 'operation-not-allowed':
        return 'تسجيل الدخول بالإيميل/كلمة السر مش متفعل في Firebase Authentication.';
      default:
        return 'حصلت مشكلة (${e.code}). حاول تاني.';
    }
  }
}
