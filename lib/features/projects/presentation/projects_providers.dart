import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/projects_repository.dart';
import '../domain/models.dart';

final projectsRepositoryProvider = Provider<ProjectsRepository>(
    (ref) => ProjectsRepository(FirebaseFirestore.instance));

/// Realtime projects (active first). Visible to every signed-in user.
final projectsProvider = StreamProvider<List<Project>>((ref) {
  final u = ref.watch(currentUserProvider).value;
  if (u == null) return const Stream.empty();
  return ref.watch(projectsRepositoryProvider).watchProjects();
});

/// Active projects only - used by the withdrawal form picker.
final activeProjectsProvider = Provider<AsyncValue<List<Project>>>((ref) {
  final all = ref.watch(projectsProvider);
  return all.whenData((l) => l.where((p) => p.isActive).toList());
});

/// Single project lookup.
final projectProvider = Provider.family<Project?, String>((ref, id) {
  final all = ref.watch(projectsProvider).value;
  if (all == null) return null;
  for (final p in all) {
    if (p.id == id) return p;
  }
  return null;
});
