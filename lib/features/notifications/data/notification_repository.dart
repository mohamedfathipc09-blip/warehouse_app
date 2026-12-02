import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../auth/presentation/auth_providers.dart';

/// One in-app notification. Personal ([toUid]) or broadcast to a role
/// ([toRole] == 'manager' = admins + storekeepers). [readBy] holds the
/// uids that opened it, so a role broadcast stays unread for the others.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.toUid,
    required this.toRole,
    required this.title,
    required this.body,
    required this.refId,
    required this.readBy,
    this.createdAt,
  });

  final String id;
  final String toUid;
  final String toRole;
  final String title;
  final String body;
  final String refId;
  final List<String> readBy;
  final DateTime? createdAt;

  bool isRead(String uid) => readBy.contains(uid);

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const <String, dynamic>{};
    return AppNotification(
      id: d.id,
      toUid: (m['toUid'] ?? '') as String,
      toRole: (m['toRole'] ?? '') as String,
      title: (m['title'] ?? '') as String,
      body: (m['body'] ?? '') as String,
      refId: (m['refId'] ?? '') as String,
      readBy: List<String>.from(m['readBy'] ?? const []),
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class NotificationRepository {
  NotificationRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _n =>
      _db.collection(Collections.notifications);

  List<AppNotification> _map(QuerySnapshot<Map<String, dynamic>> s) =>
      [for (final d in s.docs) AppNotification.fromDoc(d)];

  /// Personal notifications, plus the manager broadcast for managers.
  Stream<List<AppNotification>> watchMine(String uid, bool isManager) {
    final mine = _n
        .where('toUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
    if (!isManager) return mine.map(_map);
    final role = _n
        .where('toRole', isEqualTo: 'manager')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
    late StreamController<List<AppNotification>> ctrl;
    StreamSubscription? a, b;
    var la = const <AppNotification>[], lb = const <AppNotification>[];
    ctrl = StreamController<List<AppNotification>>(onListen: () {
      void emit() {
        final all = [...la, ...lb]..sort((x, y) => (y.createdAt ??
                DateTime(2000))
            .compareTo(x.createdAt ?? DateTime(2000)));
        ctrl.add(all);
      }

      a = mine.listen((s) {
        la = _map(s);
        emit();
      });
      b = role.listen((s) {
        lb = _map(s);
        emit();
      });
    }, onCancel: () {
      a?.cancel();
      b?.cancel();
    });
    return ctrl.stream;
  }

  Future<void> markRead(String id, String uid) =>
      _n.doc(id).update({'readBy': FieldValue.arrayUnion([uid])});

  Future<void> markAllRead(String uid, List<AppNotification> list) async {
    final batch = _db.batch();
    var any = false;
    for (final n in list) {
      if (n.isRead(uid)) continue;
      any = true;
      batch.update(_n.doc(n.id), {'readBy': FieldValue.arrayUnion([uid])});
    }
    if (any) await batch.commit();
  }

  /// Best-effort writers used by other repositories after their commit.
  static Future<void> toUser(FirebaseFirestore db, String uid, String title,
          String body, String refId) =>
      db.collection(Collections.notifications).add({
        'toUid': uid,
        'toRole': '',
        'title': title,
        'body': body,
        'refId': refId,
        'readBy': const <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      });

  static Future<void> toRole(FirebaseFirestore db, String role, String title,
          String body, String refId) =>
      db.collection(Collections.notifications).add({
        'toUid': '',
        'toRole': role,
        'title': title,
        'body': body,
        'refId': refId,
        'readBy': const <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      });
}

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepository(FirebaseFirestore.instance),
);

/// Live list for the signed-in user (personal + role broadcast).
final myNotificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final u = ref.watch(currentUserProvider).value;
  if (u == null) return const Stream.empty();
  return ref
      .watch(notificationRepositoryProvider)
      .watchMine(u.uid, u.isAdmin || u.isStorekeeper);
});

/// Unread badge count for the bell.
final unreadCountProvider = Provider<int>((ref) {
  final u = ref.watch(currentUserProvider).value;
  if (u == null) return 0;
  final list = ref.watch(myNotificationsProvider).value ?? const [];
  return list.where((n) => !n.isRead(u.uid)).length;
});
