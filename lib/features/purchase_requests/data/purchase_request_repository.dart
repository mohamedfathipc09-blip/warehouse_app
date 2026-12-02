import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../auth/domain/app_user.dart';
import '../../notifications/data/notification_repository.dart';
import '../domain/purchase_request.dart';

final purchaseRequestRepositoryProvider = Provider<PurchaseRequestRepository>(
  (ref) => PurchaseRequestRepository(FirebaseFirestore.instance),
);

class PurchaseRequestFailure implements Exception {
  const PurchaseRequestFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Technician purchase requests (purchaseRequests collection).
/// Numbering: counters/purchaseRequests {seq} increments atomically with
/// every new request -> PR-0001, PR-0002, ... The status trail lives in an
/// append-only `history` subcollection; images (max 3 per item) live as
/// base64 in an `images` subcollection, same pattern as item photos.
class PurchaseRequestRepository {
  PurchaseRequestRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _reqs =>
      _db.collection(Collections.requests);
  DocumentReference<Map<String, dynamic>> get _counter =>
      _db.collection(Collections.counters).doc(Collections.requestsCounterDoc);

  // ---------------- reads ----------------

  /// Everything the technician asked for, newest first.
  Stream<List<PurchaseRequest>> watchMine(String uid) => _reqs
      .where('byUid', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(200)
      .snapshots()
      .map(
        (s) =>
            s.docs.map((d) => PurchaseRequest.fromMap(d.id, d.data())).toList(),
      );

  /// Admin/storekeeper view.
  Stream<List<PurchaseRequest>> watchAll() => _reqs
      .orderBy('createdAt', descending: true)
      .limit(500)
      .snapshots()
      .map(
        (s) =>
            s.docs.map((d) => PurchaseRequest.fromMap(d.id, d.data())).toList(),
      );

  Stream<PurchaseRequest> watchOne(String id) => _reqs
      .doc(id)
      .snapshots()
      .map((d) => PurchaseRequest.fromMap(d.id, d.data()!));

  Stream<List<HistoryEntry>> watchHistory(String rid) => _reqs
      .doc(rid)
      .collection('history')
      .orderBy('at')
      .snapshots()
      .map(
        (s) => s.docs.map((d) => HistoryEntry.fromMap(d.id, d.data())).toList(),
      );

  /// Base64 images of the request, keyed by their doc id.
  Stream<Map<String, String>> watchImages(String rid) => _reqs
      .doc(rid)
      .collection('images')
      .snapshots()
      .map(
        (s) => {
          for (final d in s.docs) d.id: (d.data()['data'] ?? '') as String,
        },
      );

  // ---------------- create / edit (technician) ----------------

  /// Creates a request with its PR number and first history entry in one
  /// transaction, then uploads the images and links them to their items.
  Future<String> create({
    required AppUser user,
    required String priority,
    required String note,
    required List<RequestItem> items,
    Map<String, List<Uint8List>> imagesByItem = const {},
  }) async {
    if (items.isEmpty) {
      throw const PurchaseRequestFailure('ضيف صنف واحد على الأقل.');
    }
    for (final i in items) {
      if (i.name.trim().isEmpty || i.qty <= 0) {
        throw const PurchaseRequestFailure('كل صنف لازم اسم وكمية صحيحة.');
      }
      if ((imagesByItem[i.name]?.length ?? 0) > 3) {
        throw const PurchaseRequestFailure('الحد الأقصى 3 صور للصنف الواحد.');
      }
    }
    final ref = _reqs.doc();
    var number = '';
    try {
      // 1) request + counter + first history entry, atomically.
      await _db.runTransaction((tx) async {
        final snap = await tx.get(_counter);
        final seq = ((snap.data()?['seq'] ?? 0) as int) + 1;
        tx.set(_counter, {'seq': seq});
        number = 'PR-${seq.toString().padLeft(4, '0')}';
        tx.set(ref, {
          'seq': seq,
          'requestNumber': number,
          'byUid': user.uid,
          'byName': user.name,
          'priority': priority,
          'note': note.trim(),
          'status': RequestStatus.submitted,
          'items': [for (final i in items) i.toMap()],
          'supplier': '',
          'expectedDate': null,
          'decisionNote': '',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(ref.collection('history').doc(), {
          'status': RequestStatus.submitted,
          'byUid': user.uid,
          'byName': user.name,
          'note': '',
          'at': FieldValue.serverTimestamp(),
        });
      });

      // 2) images, then link their ids into the items (still editable).
      if (imagesByItem.isNotEmpty) {
        final idLists = <String, List<String>>{};
        for (final e in imagesByItem.entries) {
          final ids = <String>[];
          for (final bytes in e.value.take(3)) {
            final d = ref.collection('images').doc();
            await d.set({
              'data': base64Encode(bytes),
              'ts': FieldValue.serverTimestamp(),
            });
            ids.add(d.id);
          }
          idLists[e.key] = ids;
        }
        final linked = [
          for (final i in items)
            RequestItem(
              name: i.name,
              unit: i.unit,
              qty: i.qty,
              note: i.note,
              images: idLists[i.name] ?? const [],
              linkedItemId: i.linkedItemId,
            ).toMap(),
        ];
        await ref.update({
          'items': linked,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      // 3) best-effort heads-up to the managers (never fails the create).
      await _safeNotify(NotificationRepository.toRole(
          _db, 'manager', 'طلب شراء جديد', '$number - ${user.name}', ref.id));
      return ref.id;
    } on FirebaseException catch (e) {
      throw PurchaseRequestFailure(
        e.code == 'permission-denied'
            ? 'مفيش صلاحية.'
            : 'خطأ في قاعدة البيانات (${e.code}).',
      );
    }
  }

  /// Owner edits items/priority/note while the request is still submitted.
  Future<void> editDraft({
    required AppUser user,
    required PurchaseRequest r,
    required String priority,
    required String note,
    required List<RequestItem> items,
  }) async {
    if (r.byUid != user.uid || r.status != RequestStatus.submitted) {
      throw const PurchaseRequestFailure('التعديل متاح بس وهو لسه مطلوب.');
    }
    try {
      await _reqs.doc(r.id).update({
        ...r.toMap(),
        'priority': priority,
        'note': note.trim(),
        'items': [for (final i in items) i.toMap()],
        'createdAt': Timestamp.fromDate(r.createdAt ?? DateTime.now()),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw PurchaseRequestFailure(
        e.code == 'permission-denied'
            ? 'مفيش صلاحية.'
            : 'خطأ في قاعدة البيانات (${e.code}).',
      );
    }
  }

  /// Owner cancels while still submitted.
  Future<void> cancel(AppUser user, PurchaseRequest r) async {
    if (r.byUid != user.uid || r.status != RequestStatus.submitted) {
      throw const PurchaseRequestFailure('الإلغاء متاح بس وهو لسه مطلوب.');
    }
    await _transition(r, RequestStatus.cancelled, user);
  }

  // ---------------- management (admin / storekeeper) ----------------

  /// Notifications are best-effort: a failed write never fails the action.
  Future<void> _safeNotify(Future<void> f) async {
    try {
      await f;
    } catch (_) {}
  }

  Future<void> approve(AppUser manager, PurchaseRequest r) async {
    await _transition(
      r,
      RequestStatus.approved,
      manager,
      requireFrom: RequestStatus.submitted,
    );
    await _safeNotify(NotificationRepository.toUser(
        _db, r.byUid, 'طلبك اتعمله اعتماد', r.requestNumber, r.id));
  }

  Future<void> reject(AppUser manager, PurchaseRequest r, String reason) async {
    if (reason.trim().isEmpty) {
      throw const PurchaseRequestFailure('اكتب سبب الرفض.');
    }
    await _transition(
      r,
      RequestStatus.rejected,
      manager,
      requireFrom: RequestStatus.submitted,
      extra: {'decisionNote': reason.trim()},
    );
    await _safeNotify(NotificationRepository.toUser(_db, r.byUid,
        'طلبك اترفض', '${r.requestNumber} - السبب: ${reason.trim()}', r.id));
  }

  Future<void> markOrdered(
    AppUser manager,
    PurchaseRequest r, {
    required String supplier,
    required DateTime expectedDate,
  }) async {
    if (supplier.trim().isEmpty) {
      throw const PurchaseRequestFailure('اكتب اسم المورد.');
    }
    await _transition(
      r,
      RequestStatus.ordered,
      manager,
      requireFrom: RequestStatus.approved,
      extra: {
        'supplier': supplier.trim(),
        'expectedDate': Timestamp.fromDate(expectedDate),
      },
    );
    await _safeNotify(NotificationRepository.toUser(_db, r.byUid,
        'طلبك اتطلب', '${r.requestNumber} - المورد: ${supplier.trim()}', r.id));
  }

  /// Marks delivered. When [incrementStock] is true, every item with a
  /// linkedItemId gets its stock incremented with an "in" movement in the
  /// same transaction.
  Future<void> markDelivered(
    AppUser manager,
    PurchaseRequest r, {
    bool incrementStock = false,
  }) async {
    try {
      await _db.runTransaction((tx) async {
        final ref = _reqs.doc(r.id);
        // Firestore rule: every read must finish before the first write.
        final snap = await tx.get(ref);
        final itemSnaps = <String, DocumentSnapshot<Map<String, dynamic>>>{};
        if (incrementStock) {
          for (final i in r.items) {
            if (i.linkedItemId == null) continue;
            itemSnaps[i.linkedItemId!] = await tx.get(
                _db.collection(Collections.items).doc(i.linkedItemId));
          }
        }
        final data = snap.data();
        if (data == null || data['status'] != RequestStatus.ordered) {
          throw const PurchaseRequestFailure('الطلب مش في حالة اتطلب.');
        }
        tx.update(ref, {
          'status': RequestStatus.delivered,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(ref.collection('history').doc(), {
          'status': RequestStatus.delivered,
          'byUid': manager.uid,
          'byName': manager.name,
          'note': '',
          'at': FieldValue.serverTimestamp(),
        });
        if (incrementStock) {
          for (final i in r.items) {
            if (i.linkedItemId == null) continue;
            final itemRef = _db
                .collection(Collections.items)
                .doc(i.linkedItemId);
            final idata = itemSnaps[i.linkedItemId!]!.data();
            if (idata == null || idata['active'] != true) continue;
            final before = (idata['qty'] ?? 0) as int;
            final after = before + i.qty;
            final mv = _db.collection(Collections.movements).doc();
            tx.update(itemRef, {
              'qty': after,
              'lastMovementId': mv.id,
              'updatedAt': FieldValue.serverTimestamp(),
            });
            tx.set(mv, {
              'itemId': i.linkedItemId,
              'itemName': idata['name'],
              'trade': idata['trade'],
              'type': 'in',
              'qty': i.qty,
              'before': before,
              'after': after,
              'project': 'توريد مشتريات',
              'projectId': '',
              'note': 'اتورد من طلب شراء ${r.requestNumber}',
              'byUid': manager.uid,
              'byName': manager.name,
              'ts': FieldValue.serverTimestamp(),
            });
          }
        }
      });
    } on FirebaseException catch (e) {
      throw PurchaseRequestFailure(
        e.code == 'permission-denied'
            ? 'مفيش صلاحية.'
            : 'خطأ في قاعدة البيانات (${e.code}).',
      );
    }
    await _safeNotify(NotificationRepository.toUser(_db, r.byUid,
        'طلبك اتورد', '${r.requestNumber} - أكد الاستلام لما تستلم', r.id));
  }

  /// Technician confirms he actually received the delivered goods.
  Future<void> confirmReceived(AppUser tech, PurchaseRequest r) async {
    if (r.byUid != tech.uid || r.status != RequestStatus.delivered) {
      throw const PurchaseRequestFailure('التأكيد متاح بس بعد التوريد.');
    }
    await _transition(r, RequestStatus.received, tech);
    await _safeNotify(NotificationRepository.toRole(_db, 'manager',
        'طلب اتسلم', '${r.requestNumber} - ${tech.name} أكد الاستلام', r.id));
  }

  // ---------------- shared ----------------

  Future<void> _transition(
    PurchaseRequest r,
    String to,
    AppUser user, {
    String? requireFrom,
    Map<String, dynamic> extra = const {},
  }) async {
    if (requireFrom != null && r.status != requireFrom) {
      throw PurchaseRequestFailure(
        'الطلب مش في الحالة المطلوبة (${r.status}).',
      );
    }
    try {
      await _db.runTransaction((tx) async {
        final ref = _reqs.doc(r.id);
        final snap = await tx.get(ref);
        if (!snap.exists) throw const PurchaseRequestFailure('الطلب مش موجود.');
        if (requireFrom != null && snap.data()!['status'] != requireFrom) {
          throw const PurchaseRequestFailure('حالة الطلب اتغيرت. حدث الصفحة.');
        }
        tx.update(ref, {
          'status': to,
          ...extra,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(ref.collection('history').doc(), {
          'status': to,
          'byUid': user.uid,
          'byName': user.name,
          'note': (extra['decisionNote'] ?? '') as String,
          'at': FieldValue.serverTimestamp(),
        });
      });
    } on FirebaseException catch (e) {
      throw PurchaseRequestFailure(
        e.code == 'permission-denied'
            ? 'مفيش صلاحية.'
            : 'خطأ في قاعدة البيانات (${e.code}).',
      );
    }
  }
}
