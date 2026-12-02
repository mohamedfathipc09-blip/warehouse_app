import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../../../core/constants.dart';
import '../../auth/domain/app_user.dart';
import '../../quickout/data/cart.dart';
import '../domain/models.dart';

/// Arabic, user-facing business error.
class InventoryFailure implements Exception {
  const InventoryFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Reads / writes items and the movement ledger.
/// Every stock change is ONE Firestore transaction that updates the item and
/// appends an immutable movement (the security rules re-check all of it).
class InventoryRepository {
  InventoryRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection(Collections.items);
  CollectionReference<Map<String, dynamic>> get _moves =>
      _db.collection(Collections.movements);

  // ---------------- reads (realtime) ----------------

  /// Admin/storekeeper: all active items. Technician: only his trades.
  Stream<List<Item>> watchItems(AppUser u) {
    Query<Map<String, dynamic>> q = _items.where('active', isEqualTo: true);
    if (!u.isAdmin && !u.isStorekeeper) {
      if (u.trades.isEmpty) return Stream.value(const []);
      q = q.where('trade', whereIn: u.trades);
    }
    return q.snapshots().map((s) {
      final list = s.docs.map((d) => Item.fromMap(d.id, d.data())).toList();
      list.sort((a, b) => a.name.compareTo(b.name));
      return list;
    });
  }

  /// Movements of the last [days] days, newest first.
  Stream<List<Movement>> watchMovements(AppUser u, {int days = 400}) {
    final since = DateTime.now().subtract(Duration(days: days));
    final day = DateTime(since.year, since.month, since.day);
    Query<Map<String, dynamic>> q = _moves;
    if (!u.isAdmin && !u.isStorekeeper) {
      if (u.trades.isEmpty) return Stream.value(const []);
      q = q.where('trade', whereIn: u.trades);
    }
    q = q
        .where('ts', isGreaterThanOrEqualTo: Timestamp.fromDate(day))
        .orderBy('ts', descending: true)
        .limit(3000);
    return q.snapshots().map(
        (s) => s.docs.map((d) => Movement.fromMap(d.id, d.data())).toList());
  }

  Stream<List<ItemImage>> watchImages(String itemId) =>
      _items.doc(itemId).collection('images').snapshots().map((s) => s.docs
          .map((d) => ItemImage(d.id, (d.data()['data'] ?? '') as String))
          .toList());

  // ---------------- stock changes ----------------

  /// Add / withdraw stock for the signed-in [user].
  Future<void> applyMovement({
    required AppUser user,
    required String itemId,
    required MovementType type,
    required int qty,
    String project = '',
    String projectId = '',
    String note = '',
  }) async {
    if (qty <= 0) throw const InventoryFailure('الكمية لازم تكون رقم صحيح أكبر من صفر.');
    if (type == MovementType.out && project.trim().isEmpty) {
      throw const InventoryFailure('اكتب اسم المشروع أو الموقع.');
    }
    if (type == MovementType.adjust) {
      throw const InventoryFailure('التسوية بتتعمل من شاشة تعديل الصنف.');
    }
    if (!user.isAdmin) {
      if (type == MovementType.inn && !user.canAdd) {
        throw const InventoryFailure('مفيش عندك صلاحية الإضافة.');
      }
      if (type == MovementType.out && !user.canRemove) {
        throw const InventoryFailure('مفيش عندك صلاحية السحب.');
      }
    }
    try {
      await _db.runTransaction((tx) async {
        final ref = _items.doc(itemId);
        final snap = await tx.get(ref);
        final data = snap.data();
        if (data == null || data['active'] != true) {
          throw const InventoryFailure('الصنف ده مش موجود أو اتحذف.');
        }
        if (!user.isAdmin && !user.isStorekeeper && !user.trades.contains(data['trade'])) {
          throw const InventoryFailure('الصنف ده مش من تخصصك.');
        }
        final before = data['qty'] as int;
        final after = type == MovementType.inn ? before + qty : before - qty;
        if (after < 0) {
          throw InventoryFailure('الكمية المتاحة $before بس. مينفعش تسحب $qty.');
        }
        final mv = _moves.doc();
        tx.update(ref, {
          'qty': after,
          'lastMovementId': mv.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(mv, _movementMap(user, itemId, data, type, qty, before, after,
            project, note, projectId));
      });
    } on FirebaseException catch (e) {
      throw InventoryFailure(_fbError(e));
    }
  }

  /// Stock-taking (جرد): settle the counted qty with an adjust movement.
  /// Admin only.
  Future<void> adjustStock({
    required AppUser user,
    required String itemId,
    required int actualQty,
    required String reason,
  }) async {
    if (!user.isAdmin) throw const InventoryFailure('الجرد للمدير بس.');
    if (actualQty < 0) {
      throw const InventoryFailure('الكمية الفعلية مش ممكن تكون بالسالب.');
    }
    if (reason.trim().isEmpty) {
      throw const InventoryFailure('اكتب سبب التسوية (فرق جرد، تالف، هالك...).');
    }
    try {
      await _db.runTransaction((tx) async {
        final ref = _items.doc(itemId);
        final snap = await tx.get(ref);
        final data = snap.data();
        if (data == null || data['active'] != true) {
          throw const InventoryFailure('الصنف ده مش موجود أو اتحذف.');
        }
        final before = data['qty'] as int;
        if (before == actualQty) {
          throw const InventoryFailure('نفس الكمية المسجلة، مفيش تسوية.');
        }
        final diff = (actualQty - before).abs();
        final mv = _moves.doc();
        tx.update(ref, {
          'qty': actualQty,
          'lastMovementId': mv.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(mv, _movementMap(user, itemId, data, MovementType.adjust, diff,
            before, actualQty, 'جرد', reason));
      });
    } on FirebaseException catch (e) {
      throw InventoryFailure(_fbError(e));
    }
  }

  Map<String, dynamic> _movementMap(
          AppUser user,
          String itemId,
          Map<String, dynamic> item,
          MovementType type,
          int qty,
          int before,
          int after,
          String project,
          String note,
          [String projectId = '', String receiptId = '']) =>
      {
        'itemId': itemId,
        'itemName': item['name'],
        'trade': item['trade'],
        'type': type.key,
        'qty': qty,
        'before': before,
        'after': after,
        'project': project.trim(),
        if (projectId.isNotEmpty) 'projectId': projectId,
        if (receiptId.isNotEmpty) 'receiptId': receiptId,
        if (type == MovementType.out && item['unitPrice'] != null)
          'unitPrice': item['unitPrice'],
        'note': note.trim(),
        'byUid': user.uid,
        'byName': user.name,
        'ts': FieldValue.serverTimestamp(),
      };

  /// Batch withdrawal: N items to ONE project in ONE transaction.
  /// Writes one movement per item + one receipt doc. Returns the receipt id.
  Future<String> applyCartWithdrawal({
    required AppUser user,
    required List<CartLine> lines,
    required String project,
    required String projectId,
    String note = '',
  }) async {
    if (lines.isEmpty) throw const InventoryFailure('السلة فاضية.');
    if (project.trim().isEmpty) {
      throw const InventoryFailure('اختار المشروع الأول.');
    }
    if (!user.isAdmin && !user.canRemove) {
      throw const InventoryFailure('مفيش عندك صلاحية السحب.');
    }
    try {
      final receipt = _db.collection(Collections.receipts).doc();
      await _db.runTransaction((tx) async {
        final snaps = <String, DocumentSnapshot<Map<String, dynamic>>>{};
        for (final l in lines) {
          snaps[l.item.id] = await tx.get(_items.doc(l.item.id));
        }
        final outLines = <Map<String, dynamic>>[];
        for (final l in lines) {
          final data = snaps[l.item.id]?.data();
          if (data == null || data['active'] != true) {
            throw InventoryFailure('الصنف "${l.item.name}" مش موجود أو اتحذف.');
          }
          if (!user.isAdmin && !user.isStorekeeper && !user.trades.contains(data['trade'])) {
            throw InventoryFailure('الصنف "${l.item.name}" مش من تخصصك.');
          }
          if (l.qty <= 0 || l.qty > (data['qty'] as int)) {
            throw InventoryFailure(
                'المتاح من "${l.item.name}" هو ${data['qty']} بس.');
          }
        }
        for (final l in lines) {
          final data = snaps[l.item.id]!.data()!;
          final before = data['qty'] as int;
          final mv = _moves.doc();
          tx.update(_items.doc(l.item.id), {
            'qty': before - l.qty,
            'lastMovementId': mv.id,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          tx.set(mv, _movementMap(user, l.item.id, data, MovementType.out,
              l.qty, before, before - l.qty, project, note, projectId, receipt.id));
          outLines.add({
            'itemId': l.item.id,
            'itemName': data['name'],
            'unit': data['unit'],
            'qty': l.qty,
          });
        }
        tx.set(receipt, {
          'project': project.trim(),
          'projectId': projectId,
          'note': note.trim(),
          'byUid': user.uid,
          'byName': user.name,
          'items': outLines,
          'ts': FieldValue.serverTimestamp(),
        });
      });
      return receipt.id;
    } on FirebaseException catch (e) {
      throw InventoryFailure(_fbError(e));
    }
  }

  // ---------------- item CRUD (admin) ----------------

  /// Creates ([itemId] == null) or edits an item. [newImages] are already
  /// compressed JPEG bytes; [removeImageIds] are deleted. If [qty] differs from
  /// the stored one, an "adjust" movement is written in the same transaction.
  Future<String> saveItem({
    required AppUser admin,
    String? itemId,
    required String name,
    required String trade,
    required String unit,
    required int qty,
    required int minQty,
    int maxWithdraw = 0,
    required String location,
    double? unitPrice,
    String kind = 'consumable',
    List<Uint8List> newImages = const [],
    List<String> removeImageIds = const [],
    String adjustNote = '',
  }) async {
    if (qty < 0 || minQty < 0) {
      throw const InventoryFailure('الكميات لازم تكون أرقام صحيحة موجبة.');
    }
    try {
      final ref = itemId == null ? _items.doc() : _items.doc(itemId);
      // 1) images first (admin-only subcollection).
      final addedIds = <String>[];
      for (final bytes in newImages) {
        final d = ref.collection('images').doc();
        await d.set({'data': base64Encode(bytes), 'ts': FieldValue.serverTimestamp()});
        addedIds.add(d.id);
      }
      for (final id in removeImageIds) {
        await ref.collection('images').doc(id).delete();
      }

      // 2) final image order + a thumbnail that always matches the first image
      // (fixes the stale thumb left behind when the first image is removed).
      final oldSnap = await ref.get();
      final oldIds = List<String>.from(oldSnap.data()?['images'] ?? const []);
      final ids = [...oldIds.where((i) => !removeImageIds.contains(i)), ...addedIds];
      if (ids.length > 4) {
        throw const InventoryFailure('الحد الأقصى 4 صور للصنف.');
      }
      String? thumb;
      if (ids.isNotEmpty) {
        try {
          final Uint8List firstBytes;
          final ai = addedIds.indexOf(ids.first);
          if (ai >= 0) {
            firstBytes = newImages[ai];
          } else {
            final d = await ref.collection('images').doc(ids.first).get();
            firstBytes = base64Decode((d.data()?['data'] ?? '') as String);
          }
          if (firstBytes.isNotEmpty) thumb = await makeThumb(firstBytes);
        } catch (_) {
          thumb = null;
        }
      }

      // 3) item + movement atomically.
      await _db.runTransaction((tx) async {
        final snap = await tx.get(ref);
        final old = snap.data();
        final before = (old?['qty'] ?? 0) as int;
        final fields = <String, dynamic>{
          'name': name.trim(),
          'trade': trade,
          'unit': unit.trim(),
          'minQty': minQty,
          'maxWithdraw': maxWithdraw,
          'location': location.trim(),
          'unitPrice': unitPrice,
          'kind': kind,
          'images': ids,
          'thumb': thumb,
          'active': true,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (old == null) {
          // New item: opening balance is recorded as an "in" movement.
          fields['qty'] = qty;
          if (qty > 0) {
            final mv = _moves.doc();
            fields['lastMovementId'] = mv.id;
            tx.set(ref, fields);
            tx.set(
                mv,
                _movementMap(admin, ref.id, fields, MovementType.inn, qty, 0,
                    qty, '', 'رصيد افتتاحي'));
          } else {
            tx.set(ref, fields);
          }
        } else if (qty != before) {
          final mv = _moves.doc();
          fields['qty'] = qty;
          fields['lastMovementId'] = mv.id;
          tx.update(ref, fields);
          tx.set(
              mv,
              _movementMap(admin, ref.id, fields, MovementType.adjust,
                  (qty - before).abs(), before, qty, '', adjustNote.isEmpty ? 'تسوية من المدير' : adjustNote));
        } else {
          tx.update(ref, fields);
        }
      });
      return ref.id;
    } on FirebaseException catch (e) {
      throw InventoryFailure(_fbError(e));
    }
  }

  /// Soft delete: item disappears from lists, history stays intact.
  Future<void> softDelete(String itemId) async {
    try {
      await _items.doc(itemId).update(
          {'active': false, 'updatedAt': FieldValue.serverTimestamp()});
    } on FirebaseException catch (e) {
      throw InventoryFailure(_fbError(e));
    }
  }

  String _fbError(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'مفيش صلاحية للعملية دي.';
      case 'unavailable':
        return 'مفيش اتصال بالإنترنت. حاول تاني.';
      case 'failed-precondition':
        return 'قاعدة البيانات محتاجة فهرس. افتح رابط الفهرس من رسالة الخطأ في الـ console (التفاصيل في README).';
      default:
        return 'خطأ في قاعدة البيانات (${e.code}).';
    }
  }
}

// ---------------- image helpers ----------------

/// Resizes to max 900px and re-encodes as JPEG (< ~150 KB typically).
Future<Uint8List> compressImage(Uint8List input) =>
    compute(_compress, input);

Uint8List _compress(Uint8List input) {
  final decoded = img.decodeImage(input);
  if (decoded == null) throw const InventoryFailure('الصورة دي مش مدعومة.');
  var out = decoded.width > 900 || decoded.height > 900
      ? img.copyResize(decoded,
          width: decoded.width >= decoded.height ? 900 : null,
          height: decoded.height > decoded.width ? 900 : null)
      : decoded;
  var q = 72;
  var bytes = Uint8List.fromList(img.encodeJpg(out, quality: q));
  // Keep each image well under the Firestore document limit.
  while (bytes.length > 300 * 1024 && q > 30) {
    q -= 12;
    bytes = Uint8List.fromList(img.encodeJpg(out, quality: q));
  }
  return bytes;
}

Future<String> makeThumb(Uint8List jpeg) =>
    compute(_thumb, jpeg);

String _thumb(Uint8List jpeg) {
  final d = img.decodeImage(jpeg)!;
  final t = img.copyResize(d, width: 160);
  return base64Encode(img.encodeJpg(t, quality: 60));
}
