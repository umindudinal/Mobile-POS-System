import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/services/printer_service.dart';
import '../../../core/services/receipt_builder.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../products/presentation/add_edit_product_screen.dart';
import '../../products/providers/product_list_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/checkout_provider.dart';
import 'widgets/weight_input_dialog.dart';
import '../../settings/presentation/printer_setup_screen.dart';
import '../../../core/database/database_provider.dart';
import 'barcode_scanner_sheet.dart';
import '../../credit_ledger/presentation/customers_screen.dart';
import '../../reports/presentation/daily_report_screen.dart';
import '../../credit_ledger/providers/credit_provider.dart';
import '../../products/presentation/products_screen.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../core/services/sync_service.dart';

class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key});

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  String _searchQuery = '';

  bool _isSyncing = false;

  Future<void> _syncNow() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);

    try {
      await ref.read(syncServiceProvider).syncAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sync completed successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sync failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  Future<void> _scanBarcode() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const BarcodeScannerSheet(),
    );

    if (code == null || code.isEmpty) return;

    final db = ref.read(appDatabaseProvider);
    final product = await db.productsDao.getByBarcode(code);

    if (!mounted) return;
    if (product == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Product not found for barcode: $code')),
      );
      return;
    }

    await _onProductTap(product);
  }

  Future<void> _onProductTap(Product product) async {
    double qty = 1.0;

    if (product.unit != 'pcs') {
      final result = await showDialog<double>(
        context: context,
        builder: (_) => WeightInputDialog(
          productName: product.name,
          unit: product.unit,
          unitPrice: product.sellingPrice,
        ),
      );
      if (result == null || result <= 0) return;
      qty = result;
    }

    ref.read(cartProvider.notifier).addItem(
          productId: product.id,
          name: product.name,
          unit: product.unit,
          unitPrice: product.sellingPrice,
          costPrice: product.costPrice,
          qty: qty,
        );
  }

  void _showCartSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _CartSheet(),
    );
  }


  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsListProvider);
    final cart = ref.watch(cartProvider);
      final isOnline = ref.watch(isOnlineProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Grocery POS'),
        actions: [

          IconButton(
            icon: _isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    isOnline ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                    color: isOnline ? Colors.green : Colors.red,
                  ),
            tooltip: isOnline ? 'Sync Now' : 'Offline',
            onPressed: isOnline && !_isSyncing ? _syncNow : null,
          ),
          IconButton(
            icon: const Icon(Icons.inventory_2_outlined),
            tooltip: 'Manage Products',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProductsScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.bar_chart_outlined),
            tooltip: 'Daily Report',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DailyReportScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.menu_book_outlined),
            tooltip: 'Credit Ledger',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CustomersScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Scan Barcode',
            onPressed: _scanBarcode,
          ),
          IconButton(
            icon: const Icon(Icons.print_outlined),
            tooltip: 'Printer Setup',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PrinterSetupScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.add_box_outlined),
            tooltip: 'Add Product',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddEditProductScreen()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [

          if (!isOnline)
            Container(
              width: double.infinity,
              color: Colors.orange.shade100,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
              child: const Row(
                children: [
                  Icon(Icons.wifi_off, size: 16, color: Colors.deepOrange),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Offline Mode — බිල් local phone එකේ save වෙනවා. Internet ආවම Sync කරන්න.',
                      style: TextStyle(fontSize: 12, color: Colors.deepOrange),
                    ),
                  ),
                ],
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search products...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (val) =>
                  setState(() => _searchQuery = val.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (products) {
                final filtered = products.where((p) {
                  if (_searchQuery.isEmpty) return true;
                  return p.name.toLowerCase().contains(_searchQuery) ||
                      (p.barcode?.toLowerCase().contains(_searchQuery) ?? false);
                }).toList();

                if (filtered.isEmpty) {
                  return const Center(
                    child: Text('No products yet. Tap + to add one.'),
                  );
                }

                return GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 1.25,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final product = filtered[index];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _onProductTap(product),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                product.name,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${CurrencyFormatter.format(product.sellingPrice)} / ${product.unit}',
                                style: TextStyle(
                                  color: Colors.green.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Stock: ${product.stockQty}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: cart.items.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                  ),
                  onPressed: _showCartSheet,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('View Cart (${cart.itemCount})'),
                      Text(
                        CurrencyFormatter.format(cart.totalAmount),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _CartSheet extends ConsumerStatefulWidget {
  const _CartSheet();

  @override
  ConsumerState<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends ConsumerState<_CartSheet> {
  String _paymentMethod = 'cash'; // 'cash' or 'credit'
  String? _selectedCustomerId;

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final customersAsync = ref.watch(customersListProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Cart', style: Theme.of(context).textTheme.titleLarge),
                  TextButton(
                    onPressed: () {
                      ref.read(cartProvider.notifier).clearCart();
                      Navigator.pop(context);
                    },
                    child: const Text('Clear'),
                  ),
                ],
              ),
              const Divider(),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: cart.items.length,
                  itemBuilder: (context, index) {
                    final item = cart.items[index];
                    return ListTile(
                      title: Text(item.name),
                      subtitle: Text(
                        '${item.qty} ${item.unit} × ${CurrencyFormatter.format(item.unitPrice)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            CurrencyFormatter.format(item.totalPrice),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red),
                            onPressed: () {
                              ref
                                  .read(cartProvider.notifier)
                                  .removeItem(item.productId);
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const Divider(),
              // Cash / Credit Selector
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'cash',
                    label: Text('Cash'),
                    icon: Icon(Icons.payments_outlined),
                  ),
                  ButtonSegment(
                    value: 'credit',
                    label: Text('Credit (ණයට)'),
                    icon: Icon(Icons.menu_book_outlined),
                  ),
                ],
                selected: {_paymentMethod},
                onSelectionChanged: (selection) {
                  setState(() {
                    _paymentMethod = selection.first;
                    if (_paymentMethod == 'cash') {
                      _selectedCustomerId = null;
                    }
                  });
                },
              ),
              if (_paymentMethod == 'credit') ...[
                const SizedBox(height: 12),
                customersAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error loading customers: $e'),
                  data: (customers) {
                    if (customers.isEmpty) {
                      return const Text(
                        'මුලින්ම ණය පොතට (Credit Ledger) Customer කෙනෙක් add කරන්න.',
                        style: TextStyle(color: Colors.red),
                      );
                    }
                    return DropdownButtonFormField<String>(
                      initialValue: _selectedCustomerId,
                      decoration: const InputDecoration(
                        labelText: 'Select Customer',
                        border: OutlineInputBorder(),
                      ),
                      items: customers
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                '${c.name} (Due: ${CurrencyFormatter.format(c.creditBalance)})',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        setState(() => _selectedCustomerId = val);
                      },
                    );
                  },
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    CurrencyFormatter.format(cart.totalAmount),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () async {
                    if (_paymentMethod == 'credit' &&
                        _selectedCustomerId == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('කරුණාකර Customer කෙනෙක් තෝරන්න.'),
                        ),
                      );
                      return;
                    }

                    final itemsToPrint = List.of(cart.items);
                    final subtotalToPrint = cart.subtotal;
                    final discountToPrint = cart.discount;
                    final totalToPrint = cart.totalAmount;
                    final paidAmount =
                        _paymentMethod == 'cash' ? totalToPrint : 0.0;

                    final billNo =
                        await ref.read(checkoutProvider.notifier).checkout(
                              paymentMethod: _paymentMethod,
                              paidAmount: paidAmount,
                              customerId: _selectedCustomerId,
                            );

                    if (context.mounted && billNo != null) {
                      final bytes = await ReceiptBuilder.buildGroceryReceipt(
                        shopName: 'My Grocery Shop',
                        shopAddress: 'Main Street, City',
                        shopPhone: '077 123 4567',
                        billNumber: billNo,
                        items: itemsToPrint,
                        subtotal: subtotalToPrint,
                        discount: discountToPrint,
                        totalAmount: totalToPrint,
                        paidAmount: paidAmount,
                        paymentMethod: _paymentMethod,
                      );
                      final printed = await PrinterService.printBytes(bytes);

                      if (!context.mounted) return;
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            printed
                                ? 'Bill Saved & Printed: $billNo'
                                : 'Bill Saved: $billNo',
                          ),
                        ),
                      );
                    }
                  },
                  child: Text(
                    _paymentMethod == 'cash'
                        ? 'Complete Cash Sale'
                        : 'Save Credit Bill (ණයට)',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}