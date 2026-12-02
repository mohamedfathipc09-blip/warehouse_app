import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../inventory/domain/models.dart';

/// One line in the quick-withdrawal cart.
class CartLine {
  const CartLine(this.item, this.qty);
  final Item item;
  final int qty;
}

/// The batch-withdrawal cart (session state, not persisted).
class Cart extends Notifier<List<CartLine>> {
  @override
  List<CartLine> build() => [];

  void add(Item item) {
    final i = state.indexWhere((l) => l.item.id == item.id);
    if (i >= 0) {
      setQty(item.id, state[i].qty + 1);
    } else {
      state = [...state, CartLine(item, 1)];
    }
  }

  void setQty(String itemId, int qty) {
    state = [
      for (final l in state)
        if (l.item.id == itemId) CartLine(l.item, qty.clamp(1, l.item.qty)) else l,
    ];
  }

  void remove(String itemId) =>
      state = state.where((l) => l.item.id != itemId).toList();

  void clear() => state = [];
}

final cartProvider = NotifierProvider<Cart, List<CartLine>>(Cart.new);
