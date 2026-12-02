import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';

/// `--dart-define=USE_EMULATOR=true` points the app at the local Firebase
/// emulators (used for tests and screenshots with seeded data).
const useEmulator = bool.fromEnvironment('USE_EMULATOR');
const _host = String.fromEnvironment('EMULATOR_HOST', defaultValue: 'localhost');

Future<void> initFirebase() async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (useEmulator) {
    FirebaseAuth.instance.useAuthEmulator(_host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(_host, 8181);
  }
  // Offline cache: the app keeps working (reads first, writes queue) when the
  // connection drops, and syncs when it comes back.
  FirebaseFirestore.instance.settings =
      const Settings(persistenceEnabled: true);
}

/// Second Firebase app, used ONLY to create technician accounts so the admin
/// stays signed in on the main app (no Cloud Function needed).
Future<FirebaseAuth> secondaryAuth() async {
  FirebaseApp app;
  try {
    app = Firebase.app('secondary');
  } catch (_) {
    app = await Firebase.initializeApp(
        name: 'secondary', options: DefaultFirebaseOptions.currentPlatform);
  }
  final auth = FirebaseAuth.instanceFor(app: app);
  if (useEmulator) {
    try {
      auth.useAuthEmulator(_host, 9099);
    } catch (_) {}
  }
  return auth;
}
