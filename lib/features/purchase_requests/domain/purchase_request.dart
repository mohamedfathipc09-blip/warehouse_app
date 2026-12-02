import 'package:cloud_firestore/cloud_firestore.dart';

/// A technician's purchase request (طلب شراء) with its status trail.
/// Data layer only in this phase; screens come in the next phases.

/// One requested item. [images] are doc ids in the request's `images`
/// subcollection (max 3). [linkedItemId] optionally points at an existing
/// stock item whose qty is incremented when the request is delivered.
class RequestItem {
  const RequestItem({
    required this.name,
    required this.unit,
    required this.qty,
    this.note = '',
    this.images = const [],
    this.linkedItemId,
  });

  final String name;
  final String unit;
  final int qty;
  final String note;
  final List<String> images;
  final String? linkedItemId;

  Map<String, dynamic> toMap() => {
    'name': name.trim(),
    'unit': unit.trim(),
    'qty': qty,
    'note': note.trim(),
    'images': images,
    if (linkedItemId != null) 'linkedItemId': linkedItemId,
  };

  factory RequestItem.fromMap(Map<dynamic, dynamic> m) => RequestItem(
    name: (m['name'] ?? '') as String,
    unit: (m['unit'] ?? '') as String,
    qty: (m['qty'] ?? 0) as int,
    note: (m['note'] ?? '') as String,
    images: List<String>.from(m['images'] ?? const []),
    linkedItemId: m['linkedItemId'] as String?,
  );
}

class RequestStatus {
  static const submitted = 'submitted';
  static const approved = 'approved';
  static const ordered = 'ordered';
  static const delivered = 'delivered';
  static const received = 'received';
  static const rejected = 'rejected';
  static const cancelled = 'cancelled';

  static const all = [
    submitted,
    approved,
    ordered,
    delivered,
    received,
    rejected,
    cancelled,
  ];

  static String label(String s) => switch (s) {
    submitted => 'مطلوب',
    approved => 'معتمد',
    ordered => 'اتطلب',
    delivered => 'اتورد',
    received => 'اتسلم',
    rejected => 'مرفوض',
    cancelled => 'ملغي',
    _ => s,
  };
}

class RequestPriority {
  static const normal = 'normal';
  static const urgent = 'urgent';
  static String label(String p) => p == urgent ? 'مستعجل' : 'عادي';
}

class PurchaseRequest {
  const PurchaseRequest({
    required this.id,
    required this.seq,
    required this.requestNumber,
    required this.byUid,
    required this.byName,
    required this.priority,
    required this.note,
    required this.status,
    required this.items,
    this.supplier = '',
    this.expectedDate,
    this.decisionNote = '',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final int seq;
  final String requestNumber; // PR-0001
  final String byUid;
  final String byName;
  final String priority;
  final String note;
  final String status;
  final List<RequestItem> items;
  final String supplier;
  final DateTime? expectedDate;
  final String decisionNote; // reject reason / decision note
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isOpen =>
      status == RequestStatus.submitted ||
      status == RequestStatus.approved ||
      status == RequestStatus.ordered ||
      status == RequestStatus.delivered;

  Map<String, dynamic> toMap() => {
    'seq': seq,
    'requestNumber': requestNumber,
    'byUid': byUid,
    'byName': byName,
    'priority': priority,
    'note': note,
    'status': status,
    'items': [for (final i in items) i.toMap()],
    'supplier': supplier,
    'expectedDate': expectedDate == null
        ? null
        : Timestamp.fromDate(expectedDate!),
    'decisionNote': decisionNote,
    'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
    'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
  };

  factory PurchaseRequest.fromMap(String id, Map<String, dynamic> m) =>
      PurchaseRequest(
        id: id,
        seq: (m['seq'] ?? 0) as int,
        requestNumber: (m['requestNumber'] ?? '') as String,
        byUid: (m['byUid'] ?? '') as String,
        byName: (m['byName'] ?? '') as String,
        priority: (m['priority'] ?? RequestPriority.normal) as String,
        note: (m['note'] ?? '') as String,
        status: (m['status'] ?? RequestStatus.submitted) as String,
        items: [
          for (final i in (m['items'] as List? ?? const []))
            RequestItem.fromMap(i as Map<dynamic, dynamic>),
        ],
        supplier: (m['supplier'] ?? '') as String,
        expectedDate: (m['expectedDate'] as Timestamp?)?.toDate(),
        decisionNote: (m['decisionNote'] ?? '') as String,
        createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
        updatedAt: (m['updatedAt'] as Timestamp?)?.toDate(),
      );
}

/// One entry in the request's append-only history subcollection.
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.status,
    required this.byUid,
    required this.byName,
    this.note = '',
    this.at,
  });

  final String id;
  final String status;
  final String byUid;
  final String byName;
  final String note;
  final DateTime? at;

  factory HistoryEntry.fromMap(String id, Map<String, dynamic> m) =>
      HistoryEntry(
        id: id,
        status: (m['status'] ?? '') as String,
        byUid: (m['byUid'] ?? '') as String,
        byName: (m['byName'] ?? '') as String,
        note: (m['note'] ?? '') as String,
        at: (m['at'] as Timestamp?)?.toDate(),
      );
}
