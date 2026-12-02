import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../auth/domain/app_user.dart';
import '../../quickout/data/cart.dart';
import '../domain/pending.dart';

final withdrawalRepositoryProvider = Provider<WithdrawalRepository>(
    (ref) => WithdrawalRepository(FirebaseFirestore.instance));

/// Arabic, user-facing business error.
class WithdrawalFailure implements Exception {
  const WithdrawalFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Over-limit withdrawal requests: technician asks, admin approves or rejects.
class WithdrawalRepository {
  WithdrawalRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _reqs =>
      _db.collection(Collections.pendingWithdrawals);
  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection(Collections.items);
  CollectionReference<Map<String, dynamic>> get _moves =>
      _db.collection(Collections.movements);

  /// Admin: all requests (pending first, newest first).
  Stream<List<PendingWithdrawal>> watchAll() => _reqs.limit(300).snapshots().map((s) {
        final list = s.docs
            .map((d) => PendingWithdrawal.fromMap(d.id, d.data()))
            .toList();
        list.sort((a, b) {
          if (a.isPending != b.isPending) return a.isPending ? -1 : 1;
          return (b.ts ?? DateTime(2000)).compareTo(a.ts ?? DateTime(2000));
        });
        return list;
      });

  /// Technician: ask approval for over-limit cart lines (one doc per line).
  Future<void> requestAll({
    required AppUser user,
    required List<CartLine> lines,
    required String project,
    required String projectId,
    String note = '',
  }) async {
    if (lines.isEmpty) return;
    try {
      final batch = _db.batch();
      for (final l in lines) {
        batch.set(_reqs.doc(), {
          'itemId': l.item.id,
          'itemName': l.item.name,
          'trade': l.item.trade,
          'unit': l.item.unit,
          'qty': l.qty,
          'project': project.trim(),
          'projectId': projectId,
          'note': note.trim(),
          'byUid': user.uid,
          'byName': user.name,
          'ts': FieldValue.serverTimestamp(),
          'status': 'pending',
          'decidedBy': '',
          'decidedAt': null,
          'decisionNote': '',
        });
      }
      await batch.commit();
    } on FirebaseException catch (e) {
      throw WithdrawalFailure(e.message ?? 'حصل خطأ. جرب تاني.');
    }
  }

  /// Admin approves: the withdrawal executes (stock out + movement) and the
  /// request closes, in one transaction.
  Future<void> approve({
    required AppUser admin,
    required PendingWithdrawal req,
  }) async {
    if (!admin.isAdmin) throw const WithdrawalFailure('الموافقة للمدير بس.');
    try {
      await _db.runTransaction((tx) async {
        final rRef = _reqs.doc(req.id);
        final rData = (await tx.get(rRef)).data();
        if (rData == null || rData['status'] != 'pending') {
          throw const WithdrawalFailure('الطلب ده اتقفل قبل كده.');
        }
        final iRef = _items.doc(req.itemId);
        final iData = (await tx.get(iRef)).data();
        if (iData == null || iData['active'] != true) {
          throw const WithdrawalFailure('الصنف ده مش موجود أو اتحذف.');
        }
        final before = (iData['qty'] ?? 0) as int;
        if (before < req.qty) {
          throw WithdrawalFailure(
              'الرصيد الحالي $before بس، أقل من المطلوب ${req.qty}.');
        }
        final mv = _moves.doc();
        tx.update(iRef, {
          'qty': before - req.qty,
          'lastMovementId': mv.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(mv, {
          'itemId': req.itemId,
          'itemName': iData['name'],
          'trade': iData['trade'],
          'type': 'out',
          'qty': req.qty,
          'before': before,
          'after': before - req.qty,
          'project': req.project,
          'projectId': req.projectId,
          if (iData['unitPrice'] != null) 'unitPrice': iData['unitPrice'],
          'note': 'موافقة على طلب ${req.byName}',
          'byUid': admin.uid,
          'byName': admin.name,
          'ts': FieldValue.serverTimestamp(),
        });
        tx.update(rRef, {
          'status': 'approved',
          'decidedBy': admin.uid,
          'decidedAt': FieldValue.serverTimestamp(),
          'decisionNote': '',
        });
      });
    } on FirebaseException catch (e) {
      throw WithdrawalFailure(e.message ?? 'حصل خطأ. جرب تاني.');
    }
  }

  /// Admin rejects: the request closes, no stock change.
  Future<void> reject({
    required AppUser admin,
    required PendingWithdrawal req,
    String note = '',
  }) async {
    if (!admin.isAdmin) throw const WithdrawalFailure('الرفض للمدير بس.');
    try {
      await _reqs.doc(req.id).update({
        'status': 'rejected',
        'decidedBy': admin.uid,
        'decidedAt': FieldValue.serverTimestamp(),
        'decisionNote': note.trim(),
      });
    } on FirebaseException catch (e) {
      throw WithdrawalFailure(e.message ?? 'حصل خطأ. جرب تاني.');
    }
  }
}
