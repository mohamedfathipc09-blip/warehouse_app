// Web is configured for project warehouse-contractor. Android still has placeholders (run `flutterfire configure`).
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  static const _placeholder = 'YOUR_API_KEY';

  // Firebase project: warehouse-contractor (web app "warehouse-web").
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCSgarH7QObd63p0hpdNqit0bYC9hN1bZA',
    appId: '1:664500019233:web:9955fb11b0e811bfb8c360',
    messagingSenderId: '664500019233',
    projectId: 'warehouse-contractor',
    authDomain: 'warehouse-contractor.firebaseapp.com',
    storageBucket: 'warehouse-contractor.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: _placeholder,
    appId: 'YOUR_APP_ID',
    messagingSenderId: 'YOUR_SENDER_ID',
    projectId: 'YOUR_PROJECT_ID',
    storageBucket: 'YOUR_PROJECT_ID.appspot.com',
  );

  static FirebaseOptions get currentPlatform => kIsWeb ? web : android;

  static bool get isConfigured => currentPlatform.apiKey != _placeholder;
}
