import 'package:cloud_firestore/cloud_firestore.dart';

/// Domain model of `custody/{id}`: a tool handed to a technician (عهدة).
class Custody {
  const Custody({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.userId,
    required this.userName,
    required this.qty,
    required this.status,
    required this.condition,
    required this.note,
    this.givenAt,
    this.returnedAt,
  });

  final String id;
  final String itemId;
  final String itemName;
  final String userId;
  final String userName;
  final int qty;

  /// 'open' or 'returned'.
  final String status;

  /// '' while open; 'سليم' or 'تالف' on return.
  final String condition;
  final String note;
  final DateTime? givenAt;
  final DateTime? returnedAt;

  bool get isOpen => status == 'open';

  factory Custody.fromMap(String id, Map<String, dynamic> m) => Custody(
        id: id,
        itemId: (m['itemId'] ?? '') as String,
        itemName: (m['itemName'] ?? '') as String,
        userId: (m['userId'] ?? '') as String,
        userName: (m['userName'] ?? '') as String,
        qty: (m['qty'] ?? 0) as int,
        status: (m['status'] ?? 'open') as String,
        condition: (m['condition'] ?? '') as String,
        note: (m['note'] ?? '') as String,
        givenAt: (m['givenAt'] as Timestamp?)?.toDate(),
        returnedAt: (m['returnedAt'] as Timestamp?)?.toDate(),
      );
}

class CustodyFailure implements Exception {
  const CustodyFailure(this.message);
  final String message;
  @override
  String toString() => message;
}
