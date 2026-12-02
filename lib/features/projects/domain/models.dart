import 'package:cloud_firestore/cloud_firestore.dart';

/// Domain model of `projects/{id}`.
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.client,
    required this.location,
    required this.status,
    this.createdAt,
  });

  final String id;
  final String name;
  final String client;
  final String location;

  /// 'active' (شغال) or 'done' (خلص).
  final String status;
  final DateTime? createdAt;

  bool get isActive => status == 'active';

  factory Project.fromMap(String id, Map<String, dynamic> m) => Project(
        id: id,
        name: (m['name'] ?? '') as String,
        client: (m['client'] ?? '') as String,
        location: (m['location'] ?? '') as String,
        status: (m['status'] ?? 'active') as String,
        createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
      );
}
