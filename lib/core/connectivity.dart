import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

bool _isNone(dynamic r) =>
    r is List ? r.contains(ConnectivityResult.none) : r == ConnectivityResult.none;

/// True while the device reports no network connection.
final offlineProvider = StreamProvider<bool>((ref) async* {
  final c = Connectivity();
  yield _isNone(await c.checkConnectivity());
  await for (final r in c.onConnectivityChanged) {
    yield _isNone(r);
  }
});
