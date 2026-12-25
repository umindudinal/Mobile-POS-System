import 'package:flutter_riverpod/legacy.dart';

class CartItem {
  final String productId;
  final String name;
  final String unit; // pcs, kg, g, l
  final double unitPrice;
  final double costPrice;
  final double qty;
  final double maxStock;

  const CartItem({
    required this.productId,
    required this.name,
    required this.unit,
    required this.unitPrice,
    required this.costPrice,
    required this.qty,
    this.maxStock = double.infinity,
  });

  double get totalPrice => unitPrice * qty;

  bool get isAtMaxStock => qty >= maxStock - 1e-9;

  CartItem copyWith({double? qty, double? maxStock}) {
    return CartItem(
      productId: productId,
      name: name,
      unit: unit,
      unitPrice: unitPrice,
      costPrice: costPrice,
      qty: qty ?? this.qty,
      maxStock: maxStock ?? this.maxStock,
    );
  }
}

class CartState {
  final List<CartItem> items;
  final double discount;

  const CartState({
    this.items = const [],
    this.discount = 0.0,
  });

  double get subtotal => items.fold(0.0, (sum, item) => sum + item.totalPrice);
  double get totalAmount => (subtotal - discount).clamp(0.0, double.infinity);
  int get itemCount => items.length;

  double qtyForProduct(String productId) {
    for (final item in items) {
      if (item.productId == productId) return item.qty;
    }
    return 0.0;
  }

  CartState copyWith({List<CartItem>? items, double? discount}) {
    return CartState(
      items: items ?? this.items,
      discount: discount ?? this.discount,
    );
  }
}

class CartNotifier extends StateNotifier<CartState> {
  CartNotifier() : super(const CartState());

  /// Adds [qty] of a product to the cart if it does not exceed [maxStock].
  /// Returns `true` if added, `false` if blocked by available stock.
  bool addItem({
    required String productId,
    required String name,
    required String unit,
    required double unitPrice,
    required double costPrice,
    required double maxStock,
    double qty = 1.0,
  }) {
    if (qty <= 0 || maxStock <= 0) return false;

    final index = state.items.indexWhere((i) => i.productId == productId);

    if (index >= 0) {
      final newQty = state.items[index].qty + qty;
      if (newQty > maxStock + 1e-9) return false;

      final updated = [...state.items];
      updated[index] = updated[index].copyWith(
        qty: newQty,
        maxStock: maxStock,
      );
      state = state.copyWith(items: updated);
      return true;
    } else {
      if (qty > maxStock + 1e-9) return false;

      state = state.copyWith(
        items: [
          ...state.items,
          CartItem(
            productId: productId,
            name: name,
            unit: unit,
            unitPrice: unitPrice,
            costPrice: costPrice,
            qty: qty,
            maxStock: maxStock,
          ),
        ],
      );
      return true;
    }
  }

  /// Updates an existing cart item's quantity, enforcing its [CartItem.maxStock].
  /// Returns `true` if updated/removed, `false` if [newQty] exceeds available stock.
  bool updateQty(String productId, double newQty) {
    if (newQty <= 0) {
      removeItem(productId);
      return true;
    }

    final existingIndex =
        state.items.indexWhere((i) => i.productId == productId);
    if (existingIndex < 0) return false;

    final existing = state.items[existingIndex];
    if (newQty > existing.maxStock + 1e-9) return false;

    final updated = [...state.items];
    updated[existingIndex] = existing.copyWith(qty: newQty);
    final nextSubtotal = updated.fold(0.0, (sum, i) => sum + i.totalPrice);
    state = state.copyWith(
      items: updated,
      discount: state.discount.clamp(0.0, nextSubtotal),
    );
    return true;
  }

  void removeItem(String productId) {
    final nextItems =
        state.items.where((i) => i.productId != productId).toList();
    final nextSubtotal = nextItems.fold(0.0, (sum, i) => sum + i.totalPrice);
    state = state.copyWith(
      items: nextItems,
      discount: state.discount.clamp(0.0, nextSubtotal),
    );
  }

  void setDiscount(double discount) {
    state = state.copyWith(discount: discount.clamp(0.0, state.subtotal));
  }

  /// Replaces the active cart with items & discount from a resumed Held Bill.
  void restoreFromHeldBill({
    required List<CartItem> items,
    required double discount,
  }) {
    final nextSubtotal = items.fold(0.0, (sum, i) => sum + i.totalPrice);
    state = CartState(
      items: List<CartItem>.from(items),
      discount: discount.clamp(0.0, nextSubtotal),
    );
  }

  void clearCart() {
    state = const CartState();
  }
}

final cartProvider = StateNotifierProvider<CartNotifier, CartState>((ref) {
  return CartNotifier();
});
