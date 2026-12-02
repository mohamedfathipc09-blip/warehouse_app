import 'package:cloud_firestore/cloud_firestore.dart';

/// Stock status of an item relative to its alert threshold.
enum StockStatus { ok, low, out }

/// Domain model of `items/{id}`.
class Item {
  const Item({
    required this.id,
    required this.name,
    required this.trade,
    required this.unit,
    required this.qty,
    required this.minQty,
    this.maxWithdraw = 0,
    required this.location,
    this.imageIds = const [],
    this.thumb,
    this.unitPrice,
    this.kind = 'consumable',
    this.active = true,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String trade;
  final String unit;
  final int qty;
  final int minQty;

  /// Max qty a technician may withdraw in one go; 0 = no limit (عدم التقيد).
  final int maxWithdraw;
  final String location;
  final List<String> imageIds;

  /// Small base64 JPEG used in lists (full images live in items/{id}/images).
  final String? thumb;

  /// Optional price per unit (for project cost reports).
  final double? unitPrice;

  /// 'consumable' (مستهلك) or 'tool' (عدة) - tools are tracked as custody.
  final String kind;
  final bool active;
  final DateTime? updatedAt;

  StockStatus get status => qty <= 0
      ? StockStatus.out
      : (qty <= minQty ? StockStatus.low : StockStatus.ok);

  factory Item.fromMap(String id, Map<String, dynamic> m) => Item(
        id: id,
        name: (m['name'] ?? '') as String,
        trade: (m['trade'] ?? 'general') as String,
        unit: (m['unit'] ?? '') as String,
        qty: (m['qty'] ?? 0) as int,
        minQty: (m['minQty'] ?? 0) as int,
        maxWithdraw: (m['maxWithdraw'] ?? 0) as int,
        location: (m['location'] ?? '') as String,
        imageIds: List<String>.from(m['images'] ?? const []),
        thumb: m['thumb'] as String?,
        unitPrice: (m['unitPrice'] as num?)?.toDouble(),
        kind: (m['kind'] ?? 'consumable') as String,
        active: (m['active'] ?? true) as bool,
        updatedAt: (m['updatedAt'] as Timestamp?)?.toDate(),
      );
}

enum MovementType { inn, out, adjust }

extension MovementTypeX on MovementType {
  String get key => switch (this) {
        MovementType.inn => 'in',
        MovementType.out => 'out',
        MovementType.adjust => 'adjust',
      };
  String get label => switch (this) {
        MovementType.inn => 'إضافة',
        MovementType.out => 'سحب',
        MovementType.adjust => 'تسوية',
      };
  static MovementType parse(String s) => switch (s) {
        'in' => MovementType.inn,
        'out' => MovementType.out,
        _ => MovementType.adjust,
      };
}

/// Domain model of `movements/{id}` (immutable ledger entry).
class Movement {
  const Movement({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.trade,
    required this.type,
    required this.qty,
    required this.before,
    required this.after,
    required this.project,
    this.projectId = '',
    this.unitPrice,
    required this.note,
    required this.byUid,
    required this.byName,
    required this.ts,
  });

  final String id;
  final String itemId;
  final String itemName;
  final String trade;
  final MovementType type;
  final int qty;
  final int before;
  final int after;
  final String project;
  final String projectId;
  final double? unitPrice;
  final String note;
  final String byUid;
  final String byName;
  final DateTime ts;

  factory Movement.fromMap(String id, Map<String, dynamic> m) => Movement(
        id: id,
        itemId: (m['itemId'] ?? '') as String,
        itemName: (m['itemName'] ?? '') as String,
        trade: (m['trade'] ?? 'general') as String,
        type: MovementTypeX.parse((m['type'] ?? 'adjust') as String),
        qty: (m['qty'] ?? 0) as int,
        before: (m['before'] ?? 0) as int,
        after: (m['after'] ?? 0) as int,
        project: (m['project'] ?? '') as String,
        projectId: (m['projectId'] ?? '') as String,
        unitPrice: (m['unitPrice'] as num?)?.toDouble(),
        note: (m['note'] ?? '') as String,
        byUid: (m['byUid'] ?? '') as String,
        byName: (m['byName'] ?? '') as String,
        // serverTimestamp is null for a split second on local writes.
        ts: (m['ts'] as Timestamp?)?.toDate() ?? DateTime.now(),
      );
}

/// A picture of an item loaded from items/{id}/images.
class ItemImage {
  const ItemImage(this.id, this.base64);
  final String id;
  final String base64;
}
