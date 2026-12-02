import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants.dart';
import '../domain/models.dart';

/// Arabic, user-facing business error.
class ProjectsFailure implements Exception {
  const ProjectsFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Reads / writes the projects list. Any signed-in user can read and
/// quick-add a project (needed in the withdrawal form); only the admin
/// edits details or closes a project.
class ProjectsRepository {
  ProjectsRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _projects =>
      _db.collection(Collections.projects);

  /// All projects, active first then by name.
  Stream<List<Project>> watchProjects() => _projects.snapshots().map((s) {
        final list =
            s.docs.map((d) => Project.fromMap(d.id, d.data())).toList();
        list.sort((a, b) {
          if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
          return a.name.compareTo(b.name);
        });
        return list;
      });

  /// Creates ([id] == null) or updates a project. Returns the project id.
  Future<String> saveProject({
    String? id,
    required String name,
    String client = '',
    String location = '',
    String status = 'active',
  }) async {
    final n = name.trim();
    if (n.isEmpty) throw const ProjectsFailure('اكتب اسم المشروع.');
    if (status != 'active' && status != 'done') {
      throw const ProjectsFailure('حالة المشروع غير صحيحة.');
    }
    try {
      final ref = id == null ? _projects.doc() : _projects.doc(id);
      final data = <String, dynamic>{
        'name': n,
        'client': client.trim(),
        'location': location.trim(),
        'status': status,
      };
      if (id == null) {
        data['createdAt'] = FieldValue.serverTimestamp();
        await ref.set(data);
      } else {
        await ref.update(data);
      }
      return ref.id;
    } on FirebaseException catch (e) {
      throw ProjectsFailure(switch (e.code) {
        'permission-denied' => 'مفيش صلاحية للعملية دي.',
        'unavailable' => 'مفيش اتصال بالإنترنت. حاول تاني.',
        _ => 'خطأ في قاعدة البيانات (${e.code}).',
      });
    }
  }

  /// Close / reopen a project.
  Future<void> setStatus(String id, String status) async {
    try {
      await _projects.doc(id).update({'status': status});
    } on FirebaseException catch (e) {
      throw ProjectsFailure(switch (e.code) {
        'permission-denied' => 'مفيش صلاحية للعملية دي.',
        _ => 'خطأ في قاعدة البيانات (${e.code}).',
      });
    }
  }
}
