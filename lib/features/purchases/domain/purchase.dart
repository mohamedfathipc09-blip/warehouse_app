import 'package:cloud_firestore/cloud_firestore.dart';

/// Lifecycle of a purchase request.
enum PurchaseStatus { requested, ordered, received }

extension PurchaseStatusX on PurchaseStatus {
  String get key => switch (this) {
        PurchaseStatus.requested => 'requested',
        PurchaseStatus.ordered => 'ordered',
        PurchaseStatus.received => 'received',
      };
  String get label => switch (this) {
        PurchaseStatus.requested => 'مطلوب',
        PurchaseStatus.ordered => 'مطلوب من المورد',
        PurchaseStatus.received => 'تم الاستلام',
      };
  static PurchaseStatus parse(String s) => switch (s) {
        'ordered' => PurchaseStatus.ordered,
        'received' => PurchaseStatus.received,
        _ => PurchaseStatus.requested,
      };
}

/// Domain model of `purchases/{id}`.
class PurchaseRequest {
  const PurchaseRequest({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.trade,
    required this.unit,
    required this.supplier,
    required this.qty,
    this.unitPrice,
    required this.status,
    required this.note,
    required this.byName,
    this.createdAt,
    this.receivedAt,
  });

  final String id;
  final String itemId;
  final String itemName;
  final String trade;
  final String unit;
  final String supplier;
  final int qty;
  final double? unitPrice;
  final PurchaseStatus status;
  final String note;
  final String byName;
  final DateTime? createdAt;
  final DateTime? receivedAt;

  double? get total => unitPrice == null ? null : unitPrice! * qty;

  factory PurchaseRequest.fromMap(String id, Map<String, dynamic> m) =>
      PurchaseRequest(
        id: id,
        itemId: (m['itemId'] ?? '') as String,
        itemName: (m['itemName'] ?? '') as String,
        trade: (m['trade'] ?? 'general') as String,
        unit: (m['unit'] ?? '') as String,
        supplier: (m['supplier'] ?? '') as String,
        qty: (m['qty'] ?? 0) as int,
        unitPrice: (m['unitPrice'] as num?)?.toDouble(),
        status: PurchaseStatusX.parse((m['status'] ?? 'requested') as String),
        note: (m['note'] ?? '') as String,
        byName: (m['byName'] ?? '') as String,
        createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
        receivedAt: (m['receivedAt'] as Timestamp?)?.toDate(),
      );
}
