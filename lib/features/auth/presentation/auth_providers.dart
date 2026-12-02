import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/firebase_auth_repository.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

/// Real repository by default; tests / demo mode override it.
final authRepositoryProvider = Provider<AuthRepository>((ref) =>
    FirebaseAuthRepository(FirebaseAuth.instance, FirebaseFirestore.instance));

/// Current signed-in profile. loading -> first event not received yet.
final currentUserProvider = StreamProvider<AppUser?>(
    (ref) => ref.watch(authRepositoryProvider).watchCurrentUser());

/// Whether the first-admin setup screen is needed. Re-evaluated on every auth change.
final needsSetupProvider = FutureProvider<bool>((ref) {
  ref.watch(currentUserProvider);
  return ref.watch(authRepositoryProvider).needsFirstAdmin();
});
