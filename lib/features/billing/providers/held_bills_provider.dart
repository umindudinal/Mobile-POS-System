import 'package:flutter_riverpod/legacy.dart';
import 'package:uuid/uuid.dart';
import 'cart_provider.dart';

class HeldBill {
  final String id;
  final String label;
  final List<CartItem> items;
  final double discount;
  final DateTime heldAt;

  const HeldBill({
    required this.id,
    required this.label,
    required this.items,
    required this.discount,
    required this.heldAt,
  });

  double get subtotal => items.fold(0.0, (sum, i) => sum + i.totalPrice);
  double get totalAmount => (subtotal - discount).clamp(0.0, double.infinity);
  int get itemCount => items.length;
}

class HeldBillsNotifier extends StateNotifier<List<HeldBill>> {
  static const _uuid = Uuid();
  int _sequence = 0;

  HeldBillsNotifier() : super(const []);

  /// Parks [cart] into the held bills list with an optional customer/label [note].
  /// Returns the created [HeldBill], or `null` if the cart is empty.
  HeldBill? holdCart(CartState cart, {String? note}) {
    if (cart.items.isEmpty) return null;

    _sequence++;
    final trimmed = note?.trim() ?? '';
    final label = trimmed.isNotEmpty ? trimmed : 'Bill #$_sequence';

    final held = HeldBill(
      id: _uuid.v4(),
      label: label,
      items: List<CartItem>.unmodifiable(cart.items),
      discount: cart.discount.clamp(0.0, cart.subtotal),
      heldAt: DateTime.now(),
    );

    state = [held, ...state];
    return held;
  }

  void removeHeldBill(String id) {
    state = state.where((b) => b.id != id).toList();
  }

  void clearAll() {
    state = const [];
  }
}

final heldBillsProvider =
    StateNotifierProvider<HeldBillsNotifier, List<HeldBill>>((ref) {
  return HeldBillsNotifier();
});
