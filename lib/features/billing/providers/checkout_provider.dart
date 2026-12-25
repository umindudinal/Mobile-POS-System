import 'package:drift/drift.dart' as drift;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/utils/bill_number_generator.dart';
import '../../settings/providers/owner_pin_provider.dart';
import '../../settings/providers/staff_cashiers_provider.dart';
import 'cart_provider.dart';
import 'package:flutter_riverpod/legacy.dart';

class CheckoutNotifier extends StateNotifier<AsyncValue<String?>> {
  final Ref _ref;
  CheckoutNotifier(this._ref) : super(const AsyncValue.data(null));

  /// Returns generated billNumber on success, null on failure/empty cart
  Future<String?> checkout({
    required String paymentMethod, // cash, card, credit, qr
    required double paidAmount,
    String? customerId,
  }) async {
    final cart = _ref.read(cartProvider);
    if (cart.items.isEmpty) return null;

    state = const AsyncValue.loading();
    try {
      final db = _ref.read(appDatabaseProvider);
      final uuid = const Uuid();
      final saleId = uuid.v4();
      final billNumber = BillNumberGenerator.generate();

      final pinState = _ref.read(ownerPinProvider);
      final staffState = _ref.read(staffCashiersProvider);
      final operatorName = _ref.read(activeOperatorNameProvider);
      final activeCashierId =
          pinState.isCashierRestricted ? staffState.activeCashier?.id : null;

      final clampedDiscount = cart.discount.clamp(0.0, cart.subtotal);
      final saleEntry = SalesCompanion(
        id: drift.Value(saleId),
        billNumber: drift.Value(billNumber),
        customerId: drift.Value(customerId),
        subtotal: drift.Value(cart.subtotal),
        discount: drift.Value(clampedDiscount),
        totalAmount: drift.Value(cart.totalAmount),
        paidAmount: drift.Value(paidAmount),
        paymentMethod: drift.Value(paymentMethod),
        status: const drift.Value('completed'),
        cashierId: drift.Value(activeCashierId),
        cashierName: drift.Value(operatorName),
        createdAt: drift.Value(DateTime.now()),
        isSynced: const drift.Value(false),
      );

      final saleItemEntries = cart.items.map((item) {
        return SaleItemsCompanion(
          id: drift.Value(uuid.v4()),
          saleId: drift.Value(saleId),
          productId: drift.Value(item.productId),
          productName: drift.Value(item.name),
          unitPrice: drift.Value(item.unitPrice),
          costPrice: drift.Value(item.costPrice),
          qty: drift.Value(item.qty),
          totalPrice: drift.Value(item.totalPrice),
          isSynced: const drift.Value(false),
        );
      }).toList();

      await db.salesDao.completeSale(
        sale: saleEntry,
        items: saleItemEntries,
      );

      await _ref
          .read(saleCashierLogProvider.notifier)
          .recordSaleCashier(saleId, operatorName);

      _ref.read(cartProvider.notifier).clearCart();
      state = AsyncValue.data(billNumber);
      return billNumber;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final checkoutProvider =
    StateNotifierProvider<CheckoutNotifier, AsyncValue<String?>>((ref) {
  return CheckoutNotifier(ref);
});