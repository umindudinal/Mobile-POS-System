import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../billing/presentation/widgets/bill_receipt_dialog.dart';
import '../../billing/providers/cart_provider.dart';
import '../../credit_ledger/providers/credit_provider.dart';
import '../../settings/providers/shop_settings_provider.dart';
import '../providers/reports_provider.dart';

enum _DateRangeFilter { today, week, all }

enum _PaymentFilter { all, cash, credit }

class BillHistoryScreen extends ConsumerStatefulWidget {
  const BillHistoryScreen({super.key});

  @override
  ConsumerState<BillHistoryScreen> createState() => _BillHistoryScreenState();
}

class _BillHistoryScreenState extends ConsumerState<BillHistoryScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  _DateRangeFilter _dateFilter = _DateRangeFilter.all;
  _PaymentFilter _paymentFilter = _PaymentFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openBillReceipt(Sale sale, String? customerName) async {
    final db = ref.read(appDatabaseProvider);
    final saleItems = await db.salesDao.getItemsForSale(sale.id);
    final unitsMap = await db.salesDao.getProductUnitsMap(
      saleItems.map((i) => i.productId).whereType<String>(),
    );

    if (!mounted) return;

    final cartItems = saleItems.map((item) {
      final unit =
          item.productId != null ? (unitsMap[item.productId!] ?? 'pcs') : 'pcs';
      return CartItem(
        productId: item.productId ?? item.id,
        name: item.productName,
        unit: unit,
        unitPrice: item.unitPrice,
        costPrice: item.costPrice,
        qty: item.qty,
      );
    }).toList();

    final shopSettings = ref.read(shopSettingsProvider);

    await showDialog<void>(
      context: context,
      builder: (_) => BillReceiptDialog(
        shopSettings: shopSettings,
        billNumber: sale.billNumber,
        createdAt: sale.createdAt,
        items: cartItems,
        subtotal: sale.subtotal,
        discount: sale.discount,
        totalAmount: sale.totalAmount,
        paidAmount: sale.paidAmount,
        paymentMethod: sale.paymentMethod,
        customerName: customerName,
        isHistoryView: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final salesAsync = ref.watch(salesHistoryProvider);
    final customersMap = <String, String>{
      for (final c in ref.watch(customersListProvider).asData?.value ?? const [])
        c.id: c.name,
    };

    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final startOfWeek = startOfToday.subtract(const Duration(days: 6));
    final dateFmt = DateFormat('MMM d, hh:mm a');

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('Bill History', 'පරණ බිල් (Bill History)')),
      ),
      body: salesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(
          icon: Icons.error_outline_rounded,
          title: s.t('Could not load bills', 'පරණ බිල් load කරන්න බැරි වුණා'),
          subtitle: '$e',
        ),
        data: (allSales) {
          final filtered = allSales.where((s) {
            // Date filter
            if (_dateFilter == _DateRangeFilter.today &&
                s.createdAt.isBefore(startOfToday)) {
              return false;
            }
            if (_dateFilter == _DateRangeFilter.week &&
                s.createdAt.isBefore(startOfWeek)) {
              return false;
            }
            // Payment filter
            if (_paymentFilter == _PaymentFilter.cash &&
                s.paymentMethod != 'cash') {
              return false;
            }
            if (_paymentFilter == _PaymentFilter.credit &&
                s.paymentMethod != 'credit') {
              return false;
            }
            // Search query (bill number or customer name)
            if (_searchQuery.isNotEmpty) {
              final custName = s.customerId != null
                  ? (customersMap[s.customerId!] ?? '')
                  : '';
              final matchesBill =
                  s.billNumber.toLowerCase().contains(_searchQuery);
              final matchesCust =
                  custName.toLowerCase().contains(_searchQuery);
              if (!matchesBill && !matchesCust) return false;
            }
            return true;
          }).toList();

          final filteredTotal =
              filtered.fold(0.0, (sum, s) => sum + s.totalAmount);

          return Column(
            children: [
              // Search & Filter Header
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: s.t(
                          'Search by bill number or customer name...',
                          'Bill අංකය හෝ Customer නම සොයන්න...',
                        ),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon:
                                    const Icon(Icons.close_rounded, size: 20),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                      ),
                      onChanged: (val) => setState(
                        () => _searchQuery = val.trim().toLowerCase(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _HistoryChip(
                            label: s.t('Today', 'අද'),
                            selected: _dateFilter == _DateRangeFilter.today,
                            onTap: () => setState(
                              () => _dateFilter = _DateRangeFilter.today,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _HistoryChip(
                            label: s.t('7 Days', 'දින 7'),
                            selected: _dateFilter == _DateRangeFilter.week,
                            onTap: () => setState(
                              () => _dateFilter = _DateRangeFilter.week,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _HistoryChip(
                            label: s.t('All Dates', 'සියලු දින'),
                            selected: _dateFilter == _DateRangeFilter.all,
                            onTap: () => setState(
                              () => _dateFilter = _DateRangeFilter.all,
                            ),
                          ),
                          const VerticalDivider(width: 18, indent: 6, endIndent: 6),
                          _HistoryChip(
                            label: s.t('All Pay', 'සියල්ල'),
                            selected: _paymentFilter == _PaymentFilter.all,
                            onTap: () => setState(
                              () => _paymentFilter = _PaymentFilter.all,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _HistoryChip(
                            label: s.t('Cash', 'මුදල්'),
                            selected: _paymentFilter == _PaymentFilter.cash,
                            onTap: () => setState(
                              () => _paymentFilter = _PaymentFilter.cash,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _HistoryChip(
                            label: s.t('Credit', 'ණයට'),
                            selected: _paymentFilter == _PaymentFilter.credit,
                            onTap: () => setState(
                              () => _paymentFilter = _PaymentFilter.credit,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${filtered.length} Bills',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryDark,
                            ),
                          ),
                          Text(
                            CurrencyFormatter.format(filteredTotal),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.primaryDark,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: allSales.isEmpty
                    ? EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: s.t('No bills yet', 'තවම බිල් කිසිවක් නෑ'),
                        subtitle: s.t(
                          'Bills created from the Billing screen will appear here for viewing and reprinting.',
                          'Billing screen එකෙන් බිල් දැම්මට පස්සේ හැම පරණ බිල් එකක්ම මෙතනින් බලලා Reprint කරන්න පුළුවන්.',
                        ),
                      )
                    : filtered.isEmpty
                        ? EmptyState(
                            icon: Icons.search_off_rounded,
                            title: s.t('No matching bills', 'ගැලපෙන බිල් හමුවුණේ නෑ'),
                            subtitle: s.t(
                              'Try another date or payment filter.',
                              'වෙනත් date/payment filter එකක් තෝරන්න.',
                            ),
                            actionLabel: s.t('Show All Bills', 'සියලු බිල් පෙන්වන්න'),
                            actionIcon: Icons.refresh_rounded,
                            onAction: () {
                              _searchCtrl.clear();
                              setState(() {
                                _searchQuery = '';
                                _dateFilter = _DateRangeFilter.all;
                                _paymentFilter = _PaymentFilter.all;
                              });
                            },
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final s = filtered[index];
                              final isCash = s.paymentMethod == 'cash';
                              final custName = s.customerId != null
                                  ? customersMap[s.customerId!]
                                  : null;

                              return Card(
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => _openBillReceipt(s, custName),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 44,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: isCash
                                                ? AppTheme.primaryLight
                                                : AppTheme.dangerBg,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Icon(
                                            isCash
                                                ? Icons.payments_outlined
                                                : Icons.menu_book_outlined,
                                            color: isCash
                                                ? AppTheme.primaryGreen
                                                : AppTheme.dangerFg,
                                            size: 22,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                s.billNumber,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14,
                                                  color: AppTheme.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 2,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  Text(
                                                    dateFmt.format(s.createdAt),
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: AppTheme
                                                          .textSecondary,
                                                    ),
                                                  ),
                                                  if (custName != null &&
                                                      custName.isNotEmpty)
                                                    Text(
                                                      '• $custName',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color:
                                                            AppTheme.dangerFg,
                                                      ),
                                                    ),
                                                  if (s.discount > 0)
                                                    Text(
                                                      '• -${CurrencyFormatter.format(s.discount)}',
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color:
                                                            AppTheme.warningFg,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              CurrencyFormatter.format(
                                                s.totalAmount,
                                              ),
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14.5,
                                                color: isCash
                                                    ? AppTheme.primaryGreen
                                                    : AppTheme.dangerFg,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isCash
                                                    ? AppTheme.primaryLight
                                                    : AppTheme.dangerBg,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                isCash ? 'CASH' : 'CREDIT',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  color: isCash
                                                      ? AppTheme.primaryDark
                                                      : AppTheme.dangerFg,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HistoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _HistoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      selectedColor: AppTheme.primaryGreen,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : AppTheme.textSecondary,
      ),
      onSelected: (_) => onTap(),
    );
  }
}
