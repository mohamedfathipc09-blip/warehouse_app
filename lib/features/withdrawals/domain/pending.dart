import 'package:cloud_firestore/cloud_firestore.dart';

/// A technician withdrawal that is over the item's per-item limit and waits
/// for admin approval. Domain model of `pendingWithdrawals/{id}`.
class PendingWithdrawal {
  const PendingWithdrawal({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.trade,
    required this.unit,
    required this.qty,
    required this.project,
    required this.projectId,
    required this.note,
    required this.byUid,
    required this.byName,
    required this.status,
    this.decisionNote = '',
    this.ts,
  });

  final String id;
  final String itemId;
  final String itemName;
  final String trade;
  final String unit;
  final int qty;
  final String project;
  final String projectId;
  final String note;
  final String byUid;
  final String byName;

  /// 'pending' | 'approved' | 'rejected'
  final String status;
  final String decisionNote;
  final DateTime? ts;

  bool get isPending => status == 'pending';

  factory PendingWithdrawal.fromMap(String id, Map<String, dynamic> m) =>
      PendingWithdrawal(
        id: id,
        itemId: (m['itemId'] ?? '') as String,
        itemName: (m['itemName'] ?? '') as String,
        trade: (m['trade'] ?? 'general') as String,
        unit: (m['unit'] ?? '') as String,
        qty: (m['qty'] ?? 0) as int,
        project: (m['project'] ?? '') as String,
        projectId: (m['projectId'] ?? '') as String,
        note: (m['note'] ?? '') as String,
        byUid: (m['byUid'] ?? '') as String,
        byName: (m['byName'] ?? '') as String,
        status: (m['status'] ?? 'pending') as String,
        decisionNote: (m['decisionNote'] ?? '') as String,
        ts: (m['ts'] as Timestamp?)?.toDate(),
      );
}
