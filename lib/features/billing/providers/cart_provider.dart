import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

class CartItem {
  final String productId;
  final String name;
  final String unit; // pcs, kg, g, l
  final double unitPrice;
  final double costPrice;
  final double qty;

  const CartItem({
    required this.productId,
    required this.name,
    required this.unit,
    required this.unitPrice,
    required this.costPrice,
    required this.qty,
  });

  double get totalPrice => unitPrice * qty;

  CartItem copyWith({double? qty}) {
    return CartItem(
      productId: productId,
      name: name,
      unit: unit,
      unitPrice: unitPrice,
      costPrice: costPrice,
      qty: qty ?? this.qty,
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

  CartState copyWith({List<CartItem>? items, double? discount}) {
    return CartState(
      items: items ?? this.items,
      discount: discount ?? this.discount,
    );
  }
}

class CartNotifier extends StateNotifier<CartState> {
  CartNotifier() : super(const CartState());

  void addItem({
    required String productId,
    required String name,
    required String unit,
    required double unitPrice,
    required double costPrice,
    double qty = 1.0,
  }) {
    final index = state.items.indexWhere((i) => i.productId == productId);

    if (index >= 0) {
      final updated = [...state.items];
      updated[index] = updated[index].copyWith(qty: updated[index].qty + qty);
      state = state.copyWith(items: updated);
    } else {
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
          ),
        ],
      );
    }
  }

  void updateQty(String productId, double newQty) {
    if (newQty <= 0) {
      removeItem(productId);
      return;
    }
    final updated = state.items.map((item) {
      return item.productId == productId ? item.copyWith(qty: newQty) : item;
    }).toList();
    state = state.copyWith(items: updated);
  }

  void removeItem(String productId) {
    state = state.copyWith(
      items: state.items.where((i) => i.productId != productId).toList(),
    );
  }

  void setDiscount(double discount) {
    state = state.copyWith(discount: discount);
  }

  void clearCart() {
    state = const CartState();
  }
}

final cartProvider = StateNotifierProvider<CartNotifier, CartState>((ref) {
  return CartNotifier();
});