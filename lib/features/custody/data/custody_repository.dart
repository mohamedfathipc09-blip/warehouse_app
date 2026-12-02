import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../auth/domain/app_user.dart';
import '../domain/custody.dart';

final custodyRepositoryProvider =
    Provider<CustodyRepository>((ref) => CustodyRepository(FirebaseFirestore.instance));

class CustodyRepository {
  CustodyRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _custody =>
      _db.collection(Collections.custody);
  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection(Collections.items);
  CollectionReference<Map<String, dynamic>> get _moves =>
      _db.collection(Collections.movements);

  /// All custody docs, sorted client-side (avoids composite indexes).
  Stream<List<Custody>> watchAll() => _custody.snapshots().map((s) {
        final list =
            s.docs.map((d) => Custody.fromMap(d.id, d.data())).toList();
        list.sort((a, b) {
          if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
          return (b.givenAt ?? DateTime(2000))
              .compareTo(a.givenAt ?? DateTime(2000));
        });
        return list;
      });

  /// One technician's custody (open first, newest first).
  Stream<List<Custody>> watchMine(String uid) =>
      _custody.where('userId', isEqualTo: uid).snapshots().map((s) {
        final list =
            s.docs.map((d) => Custody.fromMap(d.id, d.data())).toList();
        list.sort((a, b) {
          if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
          return (b.givenAt ?? DateTime(2000))
              .compareTo(a.givenAt ?? DateTime(2000));
        });
        return list;
      });

  /// Active technicians for the handover picker.
  Stream<List<AppUser>> watchTechnicians() => _db
          .collection(Collections.users)
          .where('role', isEqualTo: Roles.technician)
          .where('active', isEqualTo: true)
          .snapshots()
          .map((s) =>
              s.docs.map((d) => AppUser.fromMap(d.id, d.data())).toList());

  /// Hand a tool to a technician: stock out + movement + open custody,
  /// in one transaction. Admin only.
  Future<void> giveCustody({
    required AppUser admin,
    required String itemId,
    required String techUid,
    required String techName,
    required int qty,
    String note = '',
  }) async {
    if (!admin.isAdmin) throw const CustodyFailure('التسليم للمدير بس.');
    if (qty <= 0) throw const CustodyFailure('الكمية لازم تكون أكبر من صفر.');
    try {
      await _db.runTransaction((tx) async {
        final ref = _items.doc(itemId);
        final snap = await tx.get(ref);
        final data = snap.data();
        if (data == null || data['active'] != true) {
          throw const CustodyFailure('الصنف ده مش موجود أو اتحذف.');
        }
        if ((data['kind'] ?? 'consumable') != 'tool') {
          throw const CustodyFailure('العهدة للعدة بس. الصنف ده مستهلك.');
        }
        final before = (data['qty'] ?? 0) as int;
        if (before < qty) {
          throw CustodyFailure('الكمية المتاحة $before بس.');
        }
        final mv = _moves.doc();
        final cd = _custody.doc();
        tx.update(ref, {
          'qty': before - qty,
          'lastMovementId': mv.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(mv, {
          'itemId': itemId,
          'itemName': data['name'] ?? '',
          'trade': data['trade'] ?? 'general',
          'type': 'out',
          'qty': qty,
          'before': before,
          'after': before - qty,
          'project': 'عهدة: $techName',
          'note': note.trim(),
          'byUid': admin.uid,
          'byName': admin.name,
          'ts': FieldValue.serverTimestamp(),
        });
        tx.set(cd, {
          'itemId': itemId,
          'itemName': data['name'] ?? '',
          'userId': techUid,
          'userName': techName,
          'qty': qty,
          'status': 'open',
          'condition': '',
          'note': note.trim(),
          'givenAt': FieldValue.serverTimestamp(),
          'returnedAt': null,
        });
      });
    } on FirebaseException catch (e) {
      throw CustodyFailure(e.message ?? 'حصل خطأ في التسليم.');
    }
  }

  /// Close an open custody. سليم -> stock returns with an in-movement;
  /// تالف -> custody closes without stock change. Admin only.
  Future<void> returnCustody({
    required AppUser admin,
    required String custodyId,
    required String condition,
  }) async {
    if (!admin.isAdmin) throw const CustodyFailure('الإرجاع للمدير بس.');
    if (condition != 'سليم' && condition != 'تالف') {
      throw const CustodyFailure('اختار حالة العهدة: سليم أو تالف.');
    }
    try {
      await _db.runTransaction((tx) async {
        final ref = _custody.doc(custodyId);
        final snap = await tx.get(ref);
        final data = snap.data();
        if (data == null || data['status'] != 'open') {
          throw const CustodyFailure('العهدة دي مش مفتوحة.');
        }
        final itemRef = _items.doc(data['itemId'] as String);
        final qty = (data['qty'] ?? 0) as int;
        if (condition == 'سليم') {
          final isnap = await tx.get(itemRef);
          final idata = isnap.data();
          if (idata == null || idata['active'] != true) {
            throw const CustodyFailure('الصنف الأصلي مش موجود. مينفعش ترجعه سليم.');
          }
          final before = (idata['qty'] ?? 0) as int;
          final mv = _moves.doc();
          tx.update(itemRef, {
            'qty': before + qty,
            'lastMovementId': mv.id,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          tx.set(mv, {
            'itemId': data['itemId'],
            'itemName': data['itemName'] ?? '',
            'trade': idata['trade'] ?? 'general',
            'type': 'in',
            'qty': qty,
            'before': before,
            'after': before + qty,
            'project': 'مرتجع عهدة: ${data['userName'] ?? ''}',
            'note': 'حالة العهدة: سليم',
            'byUid': admin.uid,
            'byName': admin.name,
            'ts': FieldValue.serverTimestamp(),
          });
        }
        tx.update(ref, {
          'status': 'returned',
          'condition': condition,
          'returnedAt': FieldValue.serverTimestamp(),
        });
      });
    } on FirebaseException catch (e) {
      throw CustodyFailure(e.message ?? 'حصل خطأ في الإرجاع.');
    }
  }
}
