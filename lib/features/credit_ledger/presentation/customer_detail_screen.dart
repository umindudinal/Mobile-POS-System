import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/whatsapp_helper.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../billing/presentation/widgets/bill_receipt_dialog.dart';
import '../../billing/providers/cart_provider.dart';
import '../../reports/presentation/bill_void_helper.dart';
import '../../reports/providers/reports_provider.dart';
import '../../settings/providers/shop_settings_provider.dart';
import '../providers/credit_provider.dart';
import 'record_payment_dialog.dart';

enum _StatementFilter { all, bills, payments }

class _StatementEntry {
  final DateTime createdAt;
  final Sale? sale;
  final CreditPayment? payment;

  _StatementEntry.sale(Sale this.sale)
      : payment = null,
        createdAt = sale.createdAt;

  _StatementEntry.payment(CreditPayment this.payment)
      : sale = null,
        createdAt = payment.createdAt;

  bool get isSale => sale != null;
}

class CustomerDetailScreen extends ConsumerStatefulWidget {
  final String customerId;
  final Customer? initialCustomer;

  const CustomerDetailScreen({
    super.key,
    required this.customerId,
    this.initialCustomer,
  });

  @override
  ConsumerState<CustomerDetailScreen> createState() =>
      _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends ConsumerState<CustomerDetailScreen> {
  _StatementFilter _filter = _StatementFilter.all;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  Future<void> _recordPayment(Customer customer) async {
    final s = ref.read(appStringsProvider);
    final result = await RecordPaymentDialog.show(context, customer: customer);
    if (result == null || result.amount <= 0) return;

    try {
      await ref.read(appDatabaseProvider).customersDao.recordCreditPayment(
            customerId: customer.id,
            amount: result.amount,
            note: result.note,
          );
      ref.invalidate(dailyReportProvider);
      ref.invalidate(syncStatusProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              s.t(
                'Payment recorded: ${CurrencyFormatter.format(result.amount)}',
                'ගෙවීම සටහන් කළා: ${CurrencyFormatter.format(result.amount)}',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('${s.t('Error', 'දෝෂයක්')}: $e'),
          ),
        );
      }
    }
  }

  Future<void> _sendWhatsAppReminder(Customer customer) async {
    final s = ref.read(appStringsProvider);
    final shop = ref.read(shopSettingsProvider);
    final message = WhatsAppHelper.buildCreditReminderMessage(
      shopName: shop.shopName,
      shopPhone: shop.shopPhone,
      customerName: customer.name,
      balanceDue: customer.creditBalance,
      isSinhala: s.isSi,
    );

    final launched = await WhatsAppHelper.launchCreditReminder(
      phone: customer.phone,
      message: message,
    );

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            s.t(
              'Could not open WhatsApp directly — reminder copied to clipboard!',
              'WhatsApp open කරන්න බැරි වුණා — පණිවිඩය clipboard එකට copy කළා!',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _copyReminder(Customer customer) async {
    final s = ref.read(appStringsProvider);
    final shop = ref.read(shopSettingsProvider);
    final message = WhatsAppHelper.buildCreditReminderMessage(
      shopName: shop.shopName,
      shopPhone: shop.shopPhone,
      customerName: customer.name,
      balanceDue: customer.creditBalance,
      isSinhala: s.isSi,
    );
    await Clipboard.setData(ClipboardData(text: message));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            s.t(
              'Reminder message copied!',
              'ණය සිහිකැඳවීම copy කරන ලදී!',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _editCustomer(Customer customer) async {
    final s = ref.read(appStringsProvider);
    final updated = await showDialog<({String name, String? phone})>(
      context: context,
      builder: (_) => _EditCustomerDialog(customer: customer),
    );
    if (updated == null) return;

    try {
      await ref.read(appDatabaseProvider).customersDao.updateCustomer(
            id: customer.id,
            name: updated.name,
            phone: updated.phone,
          );
      ref.invalidate(syncStatusProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              s.t('Customer details updated.', 'Customer විස්තර update කළා.'),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('${s.t('Update failed', 'Update අසාර්ථකයි')}: $e'),
          ),
        );
      }
    }
  }

  Future<void> _deleteCustomer(Customer customer) async {
    final s = ref.read(appStringsProvider);
    if (customer.creditBalance > 0.009) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.warningFg,
          content: Text(
            s.t(
              'Settle the remaining balance (${CurrencyFormatter.format(customer.creditBalance)}) before deleting this customer.',
              'මේ Customer delete කරන්න කලින් ඉතිරි ණය (${CurrencyFormatter.format(customer.creditBalance)}) පියවන්න.',
            ),
          ),
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          s.t('Delete Customer?', 'Customer මකන්නද?'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        content: Text(
          s.t(
            'Are you sure you want to delete "${customer.name}"? Past bills will stay in Bill History, while payment history for this customer will be removed.',
            '"${customer.name}" delete කරන්නද? පරණ බිල් Bill History එකේ තියෙන අතර මේ customer ගේ ගෙවීම් සටහන් ඉවත් වෙයි.',
          ),
          style: const TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.dangerFg),
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ref
          .read(appDatabaseProvider)
          .customersDao
          .deleteCustomer(customer.id);
      ref.invalidate(dailyReportProvider);
      ref.invalidate(syncStatusProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              s.t('Customer deleted.', 'Customer ඉවත් කළා.'),
            ),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('${s.t('Delete failed', 'Delete අසාර්ථකයි')}: $e'),
          ),
        );
      }
    }
  }

  Future<void> _openBillReceipt(Sale sale, Customer customer) async {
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
        customerName: customer.name,
        customerPhone: customer.phone,
        cashierName: sale.cashierName,
        isHistoryView: true,
        isSinhala: ref.read(appStringsProvider).isSi,
        status: sale.status,
        onVoidBill: sale.status == 'completed'
            ? () => BillVoidHelper.confirmAndVoidSale(
                  context,
                  ref,
                  sale: sale,
                  customerName: customer.name,
                )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final customerAsync = ref.watch(customerByIdProvider(widget.customerId));
    final salesAsync =
        ref.watch(customerCreditSalesProvider(widget.customerId));
    final paymentsAsync =
        ref.watch(customerPaymentsProvider(widget.customerId));

    final customer = customerAsync.asData?.value ?? widget.initialCustomer;

    if (customer == null) {
      if (customerAsync.isLoading) {
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      }
      return Scaffold(
        appBar: AppBar(title: Text(s.t('Customer Statement', 'ණය විස්තරය'))),
        body: EmptyState(
          icon: Icons.person_off_outlined,
          title: s.t('Customer not found', 'Customer හමුවුණේ නෑ'),
          subtitle: s.t(
            'This customer may have been deleted.',
            'මේ customer ඉවත් කර ඇත.',
          ),
        ),
      );
    }

    final hasDebt = customer.creditBalance > 0.009;
    final hasPhone = customer.phone != null && customer.phone!.trim().isNotEmpty;
    final sales = salesAsync.asData?.value ?? const <Sale>[];
    final payments = paymentsAsync.asData?.value ?? const <CreditPayment>[];

    final activeSales =
        sales.where((sale) => sale.status == 'completed').toList();
    final totalBilled = activeSales.fold(0.0, (sum, e) => sum + e.totalAmount);
    final totalPaid = payments.fold(0.0, (sum, e) => sum + e.amount);

    final timeline = <_StatementEntry>[
      if (_filter != _StatementFilter.payments)
        ...sales.map(_StatementEntry.sale),
      if (_filter != _StatementFilter.bills)
        ...payments.map(_StatementEntry.payment),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final dateTimeFmt = DateFormat('MMM d, yyyy • hh:mm a');
    final sinceFmt = DateFormat('MMM yyyy');

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('Customer Statement', 'ණය විස්තරය')),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: s.t('Edit Customer', 'විස්තර සංස්කරණය'),
            onPressed: () => _editCustomer(customer),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: s.t('Delete Customer', 'Customer මකන්න'),
            onPressed: () => _deleteCustomer(customer),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 32),
        children: [
          // Hero Balance Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: hasDebt
                    ? const [Color(0xFFB91C1C), Color(0xFFDC2626)]
                    : const [AppTheme.primaryDark, AppTheme.primaryGreen],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: (hasDebt ? AppTheme.dangerFg : AppTheme.primaryGreen)
                      .withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      child: Text(
                        _initials(customer.name),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            customer.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            hasPhone
                                ? customer.phone!
                                : s.t('No phone number', 'දුරකථන අංකයක් නෑ'),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (hasPhone)
                      IconButton(
                        onPressed: () =>
                            WhatsAppHelper.launchPhoneCall(customer.phone!),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          foregroundColor: Colors.white,
                        ),
                        tooltip: s.t('Call Customer', 'ඇමතුමක් ගන්න'),
                        icon: const Icon(Icons.call_rounded, size: 20),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  hasDebt
                      ? s.t('Current Balance Due', 'දැනට ඇති හිඟ ණය')
                      : s.t('Account Status', 'ගිණුමේ තත්වය'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white70,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasDebt
                      ? CurrencyFormatter.format(customer.creditBalance)
                      : s.t('Settled (Rs. 0.00)', 'ගෙවා අවසන් (Rs. 0.00)'),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _HeroPill(
                      icon: Icons.receipt_long_rounded,
                      label:
                          '${activeSales.length} ${s.t('Bills', 'බිල්')} • ${CurrencyFormatter.format(totalBilled)}',
                    ),
                    _HeroPill(
                      icon: Icons.payments_outlined,
                      label:
                          '${payments.length} ${s.t('Paid', 'ගෙවීම්')} • ${CurrencyFormatter.format(totalPaid)}',
                    ),
                    _HeroPill(
                      icon: Icons.calendar_today_rounded,
                      label:
                          '${s.t('Since', 'සිට')} ${sinceFmt.format(customer.createdAt)}',
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Primary Actions: Record Payment + WhatsApp Reminder + Copy
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  onPressed: hasDebt ? () => _recordPayment(customer) : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                  ),
                  icon: const Icon(Icons.payments_rounded, size: 19),
                  label: Text(
                    s.t('Record Payment', 'ගෙවීමක් සටහන් කරන්න'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: OutlinedButton.icon(
                  onPressed:
                      hasDebt ? () => _sendWhatsAppReminder(customer) : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    foregroundColor: const Color(0xFF15803D),
                    side: BorderSide(
                      color: hasDebt
                          ? const Color(0xFF16A34A)
                          : AppTheme.borderSubtle,
                    ),
                  ),
                  icon: const Icon(Icons.chat_rounded, size: 18),
                  label: Text(
                    s.t('WhatsApp', 'WhatsApp'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                height: 46,
                width: 46,
                child: OutlinedButton(
                  onPressed: hasDebt ? () => _copyReminder(customer) : null,
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                  ),
                  child: const Icon(Icons.copy_rounded, size: 18),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Statement Filter Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                s.t('Transaction History', 'ගනුදෙනු ඉතිහාසය'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                '${timeline.length} ${s.t('records', 'සටහන්')}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: Text('${s.all} (${sales.length + payments.length})'),
                  selected: _filter == _StatementFilter.all,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  selectedColor: AppTheme.primaryGreen,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _filter == _StatementFilter.all
                        ? Colors.white
                        : AppTheme.textPrimary,
                  ),
                  onSelected: (_) =>
                      setState(() => _filter = _StatementFilter.all),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text('${s.t('Credit Bills', 'ණය බිල්')} (${sales.length})'),
                  selected: _filter == _StatementFilter.bills,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  selectedColor: AppTheme.primaryGreen,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _filter == _StatementFilter.bills
                        ? Colors.white
                        : AppTheme.textPrimary,
                  ),
                  onSelected: (_) =>
                      setState(() => _filter = _StatementFilter.bills),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label:
                      Text('${s.t('Payments', 'ගෙවීම්')} (${payments.length})'),
                  selected: _filter == _StatementFilter.payments,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  selectedColor: AppTheme.primaryGreen,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _filter == _StatementFilter.payments
                        ? Colors.white
                        : AppTheme.textPrimary,
                  ),
                  onSelected: (_) =>
                      setState(() => _filter = _StatementFilter.payments),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          if (salesAsync.isLoading && paymentsAsync.isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (timeline.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: EmptyState(
                icon: Icons.receipt_long_outlined,
                title: s.t('No transactions yet', 'තවම ගනුදෙනු කිසිවක් නෑ'),
                subtitle: s.t(
                  'Credit bills and recorded repayments for this customer will appear here with dates and times.',
                  'මේ customer ගේ ණය බිල් සහ ණය ගෙවීම් දිනය හා වෙලාව සමඟ මෙතනින් බලන්න පුළුවන්.',
                ),
              ),
            )
          else
            ...timeline.map((entry) {
              if (entry.isSale) {
                final sale = entry.sale!;
                final isVoided = sale.status == 'voided';
                final unpaid = (sale.totalAmount - sale.paidAmount)
                    .clamp(0.0, double.infinity);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openBillReceipt(sale, customer),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: isVoided
                                    ? AppTheme.surfaceBg
                                    : AppTheme.dangerBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                isVoided
                                    ? Icons.block_rounded
                                    : Icons.receipt_long_rounded,
                                color: isVoided
                                    ? AppTheme.textSecondary
                                    : AppTheme.dangerFg,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${isVoided ? s.t('Voided Bill', 'අවලංගු බිල') : s.t('Credit Bill', 'ණය බිල')} • ${sale.billNumber}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      decoration: isVoided
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: isVoided
                                          ? AppTheme.textSecondary
                                          : AppTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    dateTimeFmt.format(sale.createdAt),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '+ ${CurrencyFormatter.format(unpaid > 0 ? unpaid : sale.totalAmount)}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    decoration: isVoided
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: isVoided
                                        ? AppTheme.textSecondary
                                        : AppTheme.dangerFg,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isVoided
                                      ? 'VOIDED'
                                      : s.t('View Bill ›', 'බිල බලන්න ›'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isVoided
                                        ? AppTheme.dangerFg
                                        : AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              } else {
                final payment = entry.payment!;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppTheme.primaryLight,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.check_circle_outline_rounded,
                              color: AppTheme.primaryGreen,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.t('Payment Received', 'ණය ගෙවීමක් ලැබුණා'),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  dateTimeFmt.format(payment.createdAt),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                if (payment.note != null &&
                                    payment.note!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    payment.note!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '- ${CurrencyFormatter.format(payment.amount)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.primaryGreen,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }
            }),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeroPill({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _EditCustomerDialog extends ConsumerStatefulWidget {
  final Customer customer;

  const _EditCustomerDialog({required this.customer});

  @override
  ConsumerState<_EditCustomerDialog> createState() =>
      _EditCustomerDialogState();
}

class _EditCustomerDialogState extends ConsumerState<_EditCustomerDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.customer.name);
    _phoneCtrl = TextEditingController(text: widget.customer.phone ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final phone = _phoneCtrl.text.trim();
    Navigator.pop(context, (
      name: _nameCtrl.text.trim(),
      phone: phone.isEmpty ? null : phone,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.edit_outlined, color: AppTheme.primaryGreen),
          const SizedBox(width: 8),
          Text(
            s.t('Edit Customer', 'Customer සංස්කරණය'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: s.t('Customer Name', 'Customer නම'),
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? s.t('Enter customer name', 'නම ඇතුළත් කරන්න')
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: s.t('Phone (Optional)', 'දුරකථන අංකය (විකල්පයි)'),
                  hintText: '077 123 4567',
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(s.save),
        ),
      ],
    );
  }
}
