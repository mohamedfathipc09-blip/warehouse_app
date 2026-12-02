import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../auth/domain/app_user.dart';

final auditRepositoryProvider = Provider<AuditRepository>(
    (ref) => AuditRepository(FirebaseFirestore.instance));

/// One line in the audit log (سجل التدقيق).
class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.action,
    required this.targetType,
    required this.targetName,
    required this.details,
    required this.byName,
    this.ts,
  });

  final String id;
  final String action;
  final String targetType;
  final String targetName;
  final String details;
  final String byName;
  final DateTime? ts;

  factory AuditEntry.fromMap(String id, Map<String, dynamic> m) => AuditEntry(
        id: id,
        action: (m['action'] ?? '') as String,
        targetType: (m['targetType'] ?? '') as String,
        targetName: (m['targetName'] ?? '') as String,
        details: (m['details'] ?? '') as String,
        byName: (m['byName'] ?? '') as String,
        ts: (m['ts'] as Timestamp?)?.toDate(),
      );
}

/// Append-only audit log for edits / deletes / permission changes.
/// Logging NEVER blocks the action it records.
class AuditRepository {
  AuditRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _logs =>
      _db.collection(Collections.auditLogs);

  /// Latest 500 entries, newest first.
  Stream<List<AuditEntry>> watchAll() =>
      _logs.orderBy('ts', descending: true).limit(500).snapshots().map((s) =>
          s.docs.map((d) => AuditEntry.fromMap(d.id, d.data())).toList());

  Future<void> log(
    AppUser user, {
    required String action,
    required String targetType,
    required String targetName,
    String details = '',
  }) async {
    try {
      await _logs.doc().set({
        'action': action,
        'targetType': targetType,
        'targetName': targetName,
        'details': details,
        'byUid': user.uid,
        'byName': user.name,
        'ts': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Audit is best-effort: never fail the user's action because of it.
    }
  }
}
