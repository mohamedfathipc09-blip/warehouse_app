import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../accounts/data/accounts_repository.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/inventory_repository.dart';
import '../domain/models.dart';

final inventoryRepositoryProvider = Provider<InventoryRepository>(
    (ref) => InventoryRepository(FirebaseFirestore.instance));

final accountsRepositoryProvider = Provider<AccountsRepository>(
    (ref) => AccountsRepository(FirebaseFirestore.instance));

/// Realtime items visible to the current user.
final itemsProvider = StreamProvider<List<Item>>((ref) {
  final u = ref.watch(currentUserProvider).value;
  if (u == null) return const Stream.empty();
  return ref.watch(inventoryRepositoryProvider).watchItems(u);
});

/// Realtime movements (last ~400 days) visible to the current user.
final movementsProvider = StreamProvider<List<Movement>>((ref) {
  final u = ref.watch(currentUserProvider).value;
  if (u == null) return const Stream.empty();
  return ref.watch(inventoryRepositoryProvider).watchMovements(u);
});

final itemImagesProvider = StreamProvider.family<List<ItemImage>, String>(
    (ref, id) => ref.watch(inventoryRepositoryProvider).watchImages(id));

final usersProvider = StreamProvider<List<AppUser>>(
    (ref) => ref.watch(accountsRepositoryProvider).watchUsers());

/// Item lookup helper.
Item? findItem(List<Item> items, String id) {
  for (final i in items) {
    if (i.id == id) return i;
  }
  return null;
}
