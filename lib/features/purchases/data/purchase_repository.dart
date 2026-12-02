import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../auth/domain/app_user.dart';
import '../../inventory/domain/models.dart';
import '../domain/purchase.dart';

final purchaseRepositoryProvider = Provider<PurchaseRepository>(
    (ref) => PurchaseRepository(FirebaseFirestore.instance));

/// Arabic, user-facing business error.
class PurchaseFailure implements Exception {
  const PurchaseFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Purchase requests: create from low stock, track ordering, receive into stock.
class PurchaseRepository {
  PurchaseRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _reqs =>
      _db.collection(Collections.purchaseRequests);
  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection(Collections.items);
  CollectionReference<Map<String, dynamic>> get _moves =>
      _db.collection(Collections.movements);

  /// All requests, newest first (sorted client-side, no composite index).
  Stream<List<PurchaseRequest>> watchAll() => _reqs.snapshots().map((s) {
        final list = s.docs
            .map((d) => PurchaseRequest.fromMap(d.id, d.data()))
            .toList();
        list.sort((a, b) => (b.createdAt ?? DateTime(2000))
            .compareTo(a.createdAt ?? DateTime(2000)));
        return list;
      });

  /// New request (admin only). Starts as "مطلوب".
  Future<void> create({
    required AppUser user,
    required Item item,
    required String supplier,
    required int qty,
    double? unitPrice,
    String note = '',
  }) async {
    if (!user.isAdmin) throw const PurchaseFailure('طلبات الشراء للمدير بس.');
    if (qty <= 0) throw const PurchaseFailure('الكمية لازم تكون أكبر من صفر.');
    if (supplier.trim().isEmpty) {
      throw const PurchaseFailure('اكتب اسم المورد.');
    }
    try {
      await _reqs.doc().set({
        'itemId': item.id,
        'itemName': item.name,
        'trade': item.trade,
        'unit': item.unit,
        'supplier': supplier.trim(),
        'qty': qty,
        'unitPrice': unitPrice,
        'status': PurchaseStatus.requested.key,
        'note': note.trim(),
        'byUid': user.uid,
        'byName': user.name,
        'createdAt': FieldValue.serverTimestamp(),
        'orderedAt': null,
        'receivedAt': null,
      });
    } on FirebaseException catch (e) {
      throw PurchaseFailure(e.message ?? 'حصل خطأ. جرب تاني.');
    }
  }

  /// "مطلوب" -> "مطلوب من المورد".
  Future<void> markOrdered(String id) async {
    try {
      await _reqs.doc(id).update({
        'status': PurchaseStatus.ordered.key,
        'orderedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw PurchaseFailure(e.message ?? 'حصل خطأ. جرب تاني.');
    }
  }

  /// Receive: stock in + ledger movement + close the request, one transaction.
  Future<void> receive({
    required AppUser user,
    required PurchaseRequest req,
    required int qty,
    double? unitPrice,
    String note = '',
  }) async {
    if (!user.isAdmin) throw const PurchaseFailure('الاستلام للمدير بس.');
    if (qty <= 0) throw const PurchaseFailure('الكمية لازم تكون أكبر من صفر.');
    try {
      await _db.runTransaction((tx) async {
        final rRef = _reqs.doc(req.id);
        final rData = (await tx.get(rRef)).data();
        if (rData == null) throw const PurchaseFailure('الطلب مش موجود.');
        if (rData['status'] == PurchaseStatus.received.key) {
          throw const PurchaseFailure('الطلب ده اتسلم قبل كده.');
        }
        final iRef = _items.doc(req.itemId);
        final iData = (await tx.get(iRef)).data();
        if (iData == null || iData['active'] != true) {
          throw const PurchaseFailure('الصنف ده مش موجود أو اتحذف.');
        }
        final before = (iData['qty'] ?? 0) as int;
        final after = before + qty;
        final mv = _moves.doc();
        tx.update(iRef, {
          'qty': after,
          'lastMovementId': mv.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(mv, {
          'itemId': req.itemId,
          'itemName': iData['name'],
          'trade': iData['trade'],
          'type': 'in',
          'qty': qty,
          'before': before,
          'after': after,
          'project': 'مشتريات: ${req.supplier}',
          'unitPrice': ?unitPrice,
          'note': note.trim(),
          'byUid': user.uid,
          'byName': user.name,
          'ts': FieldValue.serverTimestamp(),
        });
        tx.update(rRef, {
          'status': PurchaseStatus.received.key,
          'receivedAt': FieldValue.serverTimestamp(),
          'qty': qty,
          'unitPrice': unitPrice,
          if (note.trim().isNotEmpty) 'note': note.trim(),
        });
      });
    } on FirebaseException catch (e) {
      throw PurchaseFailure(e.message ?? 'حصل خطأ. جرب تاني.');
    }
  }
}
