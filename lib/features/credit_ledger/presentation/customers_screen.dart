import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../reports/providers/reports_provider.dart';
import '../providers/credit_provider.dart';

enum _CustomerFilter { all, withDue, settled }

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  _CustomerFilter _filter = _CustomerFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddCustomerDialog() async {
    final result = await showDialog<({String name, String? phone, double opening})>(
      context: context,
      builder: (_) => const _AddCustomerDialog(),
    );

    if (result != null) {
      await ref.read(appDatabaseProvider).customersDao.addCustomer(
            name: result.name,
            phone: result.phone,
            openingBalance: result.opening,
          );
      ref.invalidate(dailyReportProvider);
      ref.invalidate(syncStatusProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text('Customer added: ${result.name}'),
          ),
        );
      }
    }
  }

  Future<void> _showPaymentDialog(Customer customer) async {
    final result = await showDialog<({double amount, String? note})>(
      context: context,
      builder: (_) => _RecordPaymentDialog(customer: customer),
    );

    if (result != null && result.amount > 0) {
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
              'Payment recorded: ${CurrencyFormatter.format(result.amount)}',
            ),
          ),
        );
      }
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final customersAsync = ref.watch(customersListProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('Credit Book', 'ණය පොත')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'customers_fab',
        onPressed: _showAddCustomerDialog,
        icon: const Icon(Icons.person_add_rounded),
        label: Text(s.t('Add Customer', 'Customer එකතු කරන්න')),
      ),
      body: customersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(
          icon: Icons.error_outline_rounded,
          title: s.t('Could not load data', 'දත්ත load කරන්න බැරි වුණා'),
          subtitle: '$e',
        ),
        data: (customers) {
          final totalDue =
              customers.fold(0.0, (sum, c) => sum + c.creditBalance);
          final dueCount = customers.where((c) => c.creditBalance > 0).length;

          final filtered = customers.where((c) {
            if (_searchQuery.isNotEmpty) {
              final matchesName = c.name.toLowerCase().contains(_searchQuery);
              final matchesPhone =
                  c.phone?.toLowerCase().contains(_searchQuery) ?? false;
              if (!matchesName && !matchesPhone) return false;
            }
            switch (_filter) {
              case _CustomerFilter.all:
                return true;
              case _CustomerFilter.withDue:
                return c.creditBalance > 0;
              case _CustomerFilter.settled:
                return c.creditBalance <= 0;
            }
          }).toList();

          return Column(
            children: [
              // Summary Banner + Search
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: totalDue > 0
                              ? const [Color(0xFFB91C1C), Color(0xFFDC2626)]
                              : const [
                                  AppTheme.primaryDark,
                                  AppTheme.primaryGreen,
                                ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              totalDue > 0
                                  ? Icons.menu_book_rounded
                                  : Icons.verified_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.t('Total Credit Due', 'මුළු හිඟ ණය'),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  CurrencyFormatter.format(totalDue),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$dueCount / ${customers.length}\nDue',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: s.t(
                          'Search by customer name or phone...',
                          'Customer නම හෝ දුරකථන අංකය...',
                        ),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 20),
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
                          _CreditFilterChip(
                            label: '${s.all} (${customers.length})',
                            selected: _filter == _CustomerFilter.all,
                            onTap: () =>
                                setState(() => _filter = _CustomerFilter.all),
                          ),
                          const SizedBox(width: 8),
                          _CreditFilterChip(
                            label: '${s.t('Due', 'ණය ඇති')} ($dueCount)',
                            selected: _filter == _CustomerFilter.withDue,
                            onTap: () => setState(
                              () => _filter = _CustomerFilter.withDue,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _CreditFilterChip(
                            label:
                                '${s.t('Settled', 'ගෙවා අවසන්')} (${customers.length - dueCount})',
                            selected: _filter == _CustomerFilter.settled,
                            onTap: () => setState(
                              () => _filter = _CustomerFilter.settled,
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
                child: customers.isEmpty
                    ? EmptyState(
                        icon: Icons.people_outline_rounded,
                        title: s.t('No customers yet', 'තවම Customers ලා නෑ'),
                        subtitle: s.t(
                          'Add credit customers here to track their balances and payments.',
                          'ණයට බඩු ගන්නා Customers ලා මෙහි එකතු කරලා ඔවුන්ගේ ණය ශේෂය track කරන්න.',
                        ),
                        actionLabel:
                            s.t('Add First Customer', 'පළමු Customer එකතු කරන්න'),
                        actionIcon: Icons.person_add_rounded,
                        onAction: _showAddCustomerDialog,
                      )
                    : filtered.isEmpty
                        ? EmptyState(
                            icon: Icons.search_off_rounded,
                            title: s.t('No matching customers', 'Customer කෙනෙක් හමුවුණේ නෑ'),
                            subtitle: s.t(
                              'Try another name or filter.',
                              'වෙනත් නමක් හෝ filter එකක් බලන්න.',
                            ),
                            actionLabel: s.t('Show All', 'සියල්ල පෙන්වන්න'),
                            actionIcon: Icons.refresh_rounded,
                            onAction: () {
                              _searchCtrl.clear();
                              setState(() {
                                _searchQuery = '';
                                _filter = _CustomerFilter.all;
                              });
                            },
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final c = filtered[index];
                              final hasDebt = c.creditBalance > 0;

                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 23,
                                        backgroundColor: hasDebt
                                            ? AppTheme.dangerBg
                                            : AppTheme.primaryLight,
                                        child: Text(
                                          _initials(c.name),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                            color: hasDebt
                                                ? AppTheme.dangerFg
                                                : AppTheme.primaryGreen,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              c.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15.5,
                                                color: AppTheme.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.phone_outlined,
                                                  size: 13.5,
                                                  color: AppTheme.textSecondary,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  (c.phone != null &&
                                                          c.phone!.isNotEmpty)
                                                      ? c.phone!
                                                      : 'No phone number',
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    color:
                                                        AppTheme.textSecondary,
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
                                            hasDebt
                                                ? CurrencyFormatter.format(
                                                    c.creditBalance,
                                                  )
                                                : 'Settled',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14.5,
                                              color: hasDebt
                                                  ? AppTheme.dangerFg
                                                  : AppTheme.primaryGreen,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          if (hasDebt) ...[
                                            const SizedBox(height: 6),
                                            SizedBox(
                                              height: 34,
                                              child: FilledButton.tonal(
                                                onPressed: () =>
                                                    _showPaymentDialog(c),
                                                style: FilledButton.styleFrom(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 14,
                                                  ),
                                                  backgroundColor:
                                                      AppTheme.primaryLight,
                                                  foregroundColor:
                                                      AppTheme.primaryDark,
                                                  minimumSize: Size.zero,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      10,
                                                    ),
                                                  ),
                                                ),
                                                child: const Text(
                                                  'Pay (ගෙවන්න)',
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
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

class _CreditFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CreditFilterChip({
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

class _AddCustomerDialog extends StatefulWidget {
  const _AddCustomerDialog();

  @override
  State<_AddCustomerDialog> createState() => _AddCustomerDialogState();
}

class _AddCustomerDialogState extends State<_AddCustomerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _openingCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _openingCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final phone = _phoneCtrl.text.trim();
    final opening = double.tryParse(_openingCtrl.text.trim()) ?? 0.0;
    Navigator.pop(context, (
      name: _nameCtrl.text.trim(),
      phone: phone.isEmpty ? null : phone,
      opening: opening < 0 ? 0.0 : opening,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.person_add_rounded, color: AppTheme.primaryGreen),
          SizedBox(width: 10),
          Text(
            'Add Customer',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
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
                decoration: const InputDecoration(
                  labelText: 'Customer Name (නම)',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'නම ඇතුළත් කරන්න' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone (Optional)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _openingCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Opening Balance / පෙර ණය (Optional)',
                  prefixText: 'Rs. ',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Save Customer'),
        ),
      ],
    );
  }
}

class _RecordPaymentDialog extends StatefulWidget {
  final Customer customer;

  const _RecordPaymentDialog({required this.customer});

  @override
  State<_RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends State<_RecordPaymentDialog> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _setAmount(double val) {
    _amountCtrl.text = val == val.roundToDouble()
        ? val.toStringAsFixed(0)
        : val.toStringAsFixed(2);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final due = widget.customer.creditBalance;
    final paid = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final remaining = (due - paid).clamp(0.0, double.infinity);

    return AlertDialog(
      title: Text(
        'Payment: ${widget.customer.name}',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.dangerBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  const Text(
                    'Balance Due',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.dangerFg,
                    ),
                  ),
                  Text(
                    CurrencyFormatter.format(due),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.dangerFg,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountCtrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Paid Amount (ගෙවන මුදල)',
                prefixText: 'Rs. ',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('Full Amount'),
                  onPressed: () => _setAmount(due),
                ),
                if (due >= 200)
                  ActionChip(
                    label: const Text('50%'),
                    onPressed: () => _setAmount((due / 2).roundToDouble()),
                  ),
                if (due > 500)
                  ActionChip(
                    label: const Text('Rs. 500'),
                    onPressed: () => _setAmount(500),
                  ),
                if (due > 1000)
                  ActionChip(
                    label: const Text('Rs. 1,000'),
                    onPressed: () => _setAmount(1000),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Note (Optional)',
                hintText: 'e.g., Cash / Bank transfer',
              ),
            ),
            if (paid > 0) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    const Text(
                      'Remaining Due (ඉතිරි ණය)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primaryDark,
                      ),
                    ),
                    Text(
                      CurrencyFormatter.format(remaining),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primaryDark,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: paid > 0
              ? () {
                  final note = _noteCtrl.text.trim();
                  Navigator.pop(context, (
                    amount: paid,
                    note: note.isEmpty ? null : note,
                  ));
                }
              : null,
          child: const Text('Record Payment'),
        ),
      ],
    );
  }
}
