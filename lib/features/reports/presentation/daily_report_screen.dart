import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/whatsapp_helper.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../products/presentation/add_edit_product_screen.dart';
import '../../settings/providers/shop_settings_provider.dart';
import '../providers/reports_provider.dart';
import 'bill_history_screen.dart';

class DailyReportScreen extends ConsumerWidget {
  const DailyReportScreen({super.key});

  String _formatQty(double qty, String unit) {
    if (unit == 'pcs' || qty == qty.roundToDouble()) {
      return qty.toStringAsFixed(0);
    }
    return qty.toStringAsFixed(2);
  }

  String _periodRangeLabel(ReportFilterState filter, bool isSi) {
    final fullFmt = DateFormat('EEE, d MMM yyyy');
    final shortFmt = DateFormat('d MMM');
    final endInclusive = filter.inclusiveEndDate;

    switch (filter.period) {
      case ReportPeriod.today:
        return fullFmt.format(filter.startDate);
      case ReportPeriod.week:
        return '${shortFmt.format(filter.startDate)} – ${shortFmt.format(endInclusive)} (${isSi ? 'දින 7' : '7 Days'})';
      case ReportPeriod.month:
        return DateFormat('MMMM yyyy').format(filter.startDate);
      case ReportPeriod.custom:
        if (filter.startDate == endInclusive) {
          return fullFmt.format(filter.startDate);
        }
        return '${shortFmt.format(filter.startDate)} – ${shortFmt.format(endInclusive)}';
    }
  }

  Future<void> _pickCustomDateRange(
    BuildContext context,
    WidgetRef ref,
    ReportFilterState current,
  ) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: DateTimeRange(
        start: current.startDate,
        end: current.inclusiveEndDate.isAfter(now)
            ? DateTime(now.year, now.month, now.day)
            : current.inclusiveEndDate,
      ),
    );
    if (picked != null) {
      ref
          .read(reportFilterProvider.notifier)
          .selectCustomRange(picked.start, picked.end);
    }
  }

  String _buildSummaryText(
    WidgetRef ref,
    DailyReportData report,
    ReportFilterState filter,
  ) {
    final s = ref.read(appStringsProvider);
    final shop = ref.read(shopSettingsProvider);
    return WhatsAppHelper.buildReportSummaryMessage(
      shopName: shop.shopName,
      periodLabel: _periodRangeLabel(filter, s.isSi),
      totalSales: report.totalSales,
      billCount: report.billCount,
      cashSales: report.cashSales,
      cardSales: report.cardSales,
      qrSales: report.qrSales,
      creditCollections: report.creditCollections,
      creditSales: report.creditSales,
      totalProfit: report.totalProfit,
      totalDiscounts: report.totalDiscounts,
      totalCreditDue: report.totalCreditBalance,
      lowStockCount: report.lowStockProducts.length,
      topItems: report.topProducts
          .map(
            (p) => (
              name: p.productName,
              qtyText: '${_formatQty(p.qtySold, p.unit)} ${p.unit}',
              revenue: p.totalRevenue,
            ),
          )
          .toList(),
      isSinhala: s.isSi,
    );
  }

  Future<void> _shareViaWhatsApp(
    BuildContext context,
    WidgetRef ref,
    DailyReportData report,
    ReportFilterState filter,
  ) async {
    final s = ref.read(appStringsProvider);
    final text = _buildSummaryText(ref, report, filter);
    final launched = await WhatsAppHelper.launchCreditReminder(
      message: text,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            s.t(
              'Report summary copied to clipboard!',
              'වාර්තා සාරාංශය clipboard එකට copy කළා!',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _copySummary(
    BuildContext context,
    WidgetRef ref,
    DailyReportData report,
    ReportFilterState filter,
  ) async {
    final s = ref.read(appStringsProvider);
    final text = _buildSummaryText(ref, report, filter);
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            s.t(
              'Report summary copied!',
              'වාර්තා සාරාංශය copy කරන ලදී!',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final filter = ref.watch(reportFilterProvider);
    final reportAsync = ref.watch(dailyReportProvider);
    final periodLabel = _periodRangeLabel(filter, s.isSi);

    final heroSalesTitle = switch (filter.period) {
      ReportPeriod.today => s.t("Today's Sales", 'අද මුළු විකුණුම්'),
      ReportPeriod.week => s.t('Last 7 Days Sales', 'පසුගිය දින 7 විකුණුම්'),
      ReportPeriod.month => s.t("This Month's Sales", 'මේ මාසයේ විකුණුම්'),
      ReportPeriod.custom => s.t('Selected Period Sales', 'තෝරාගත් කාලයේ විකුණුම්'),
    };

    final reportTitle = s.t('Sales & Reports', 'විකුණුම් වාර්තා');

    return OwnerLockGate(
      screenTitle: reportTitle,
      lockedDescription: s.t(
        'Sales totals, profit margins, and cash drawer reports are hidden in Cashier Mode. Enter Owner PIN to view.',
        'Cashier Mode හිදී විකුණුම්, ලාභ සහ Cash Drawer වාර්තා සඟවා ඇත. බැලීමට Owner PIN එක ඇතුළත් කරන්න.',
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text(reportTitle),
        actions: [
          const OwnerLockActionButton(),
          if (reportAsync.asData?.value != null)
            IconButton(
              icon: const Icon(Icons.share_rounded),
              tooltip: s.t('Share WhatsApp Report', 'WhatsApp වාර්තාව බෙදාගන්න'),
              onPressed: () => _shareViaWhatsApp(
                context,
                ref,
                reportAsync.asData!.value,
                filter,
              ),
            ),
          IconButton(
            icon: const Icon(Icons.receipt_long_rounded),
            tooltip: s.t('Bill History', 'පරණ බිල්'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BillHistoryScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: s.t('Refresh', 'යාවත්කාලීන කරන්න'),
            onPressed: () => ref.invalidate(dailyReportProvider),
          ),
        ],
      ),
      body: Column(
        children: [
          // Period Selector Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _PeriodPill(
                    label: s.t('Today', 'අද'),
                    selected: filter.period == ReportPeriod.today,
                    onTap: () => ref
                        .read(reportFilterProvider.notifier)
                        .selectPeriod(ReportPeriod.today),
                  ),
                  const SizedBox(width: 8),
                  _PeriodPill(
                    label: s.t('7 Days', 'දින 7'),
                    selected: filter.period == ReportPeriod.week,
                    onTap: () => ref
                        .read(reportFilterProvider.notifier)
                        .selectPeriod(ReportPeriod.week),
                  ),
                  const SizedBox(width: 8),
                  _PeriodPill(
                    label: s.t('This Month', 'මේ මාසය'),
                    selected: filter.period == ReportPeriod.month,
                    onTap: () => ref
                        .read(reportFilterProvider.notifier)
                        .selectPeriod(ReportPeriod.month),
                  ),
                  const SizedBox(width: 8),
                  _PeriodPill(
                    label: filter.period == ReportPeriod.custom
                        ? '${DateFormat('d MMM').format(filter.startDate)}–${DateFormat('d MMM').format(filter.inclusiveEndDate)}'
                        : s.t('Custom', 'දින තෝරන්න'),
                    icon: Icons.date_range_rounded,
                    selected: filter.period == ReportPeriod.custom,
                    onTap: () => _pickCustomDateRange(context, ref, filter),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: reportAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => EmptyState(
                icon: Icons.error_outline_rounded,
                title: s.t(
                  'Could not load report',
                  'වාර්තාව load කරන්න බැරි වුණා',
                ),
                subtitle: '$e',
                actionLabel: s.t('Retry', 'නැවත උත්සාහ කරන්න'),
                actionIcon: Icons.refresh_rounded,
                onAction: () => ref.invalidate(dailyReportProvider),
              ),
              data: (report) {
                final marginPct = report.totalSales > 0
                    ? (report.totalProfit / report.totalSales) * 100
                    : 0.0;

                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(dailyReportProvider),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    children: [
                      // Hero Sales Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              AppTheme.primaryDark,
                              AppTheme.primaryGreen,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  AppTheme.primaryGreen.withValues(alpha: 0.28),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.calendar_today_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            periodLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.point_of_sale_rounded,
                                  color: Colors.white70,
                                  size: 24,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              heroSalesTitle,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                CurrencyFormatter.format(report.totalSales),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _HeroMiniPill(
                                  icon: Icons.receipt_long_rounded,
                                  label:
                                      '${report.billCount} ${s.t('Bills', 'බිල්')}',
                                ),
                                _HeroMiniPill(
                                  icon: Icons.trending_up_rounded,
                                  label:
                                      '${s.t('Margin', 'ලාභ ප්‍රතිශතය')} ${marginPct.toStringAsFixed(1)}%',
                                ),
                                if (report.totalDiscounts > 0)
                                  _HeroMiniPill(
                                    icon: Icons.local_offer_outlined,
                                    label:
                                        '-${CurrencyFormatter.format(report.totalDiscounts)}',
                                  ),
                                if (report.voidedBillCount > 0)
                                  _HeroMiniPill(
                                    icon: Icons.block_rounded,
                                    label:
                                        '${report.voidedBillCount} ${s.t('Voided', 'අවලංගු')}',
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Cash Drawer Reconciliation Card
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryLight,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.account_balance_wallet_rounded,
                                      color: AppTheme.primaryGreen,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.t(
                                            'Cash Drawer Summary',
                                            'Cash Drawer සාරාංශය',
                                          ),
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          s.t(
                                            'Cash Sales + Credit Payments Collected',
                                            'මුදල් විකුණුම් + ලැබුණු ණය ගෙවීම්',
                                          ),
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              _DrawerLineRow(
                                label: s.t('Cash Sales', 'මුදල් විකුණුම් (Cash)'),
                                amount: CurrencyFormatter.format(
                                  report.cashSales,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _DrawerLineRow(
                                label: s.t(
                                  '+ Credit Payments Collected',
                                  '+ ලැබුණු ණය ගෙවීම්',
                                ),
                                amount:
                                    '+ ${CurrencyFormatter.format(report.creditCollections)}',
                                valueColor: AppTheme.primaryGreen,
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 10),
                                child: Divider(height: 1),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryLight,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        s.t(
                                          'Expected Cash in Drawer',
                                          'අතේ තියෙන්න ඕන මුදල',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.primaryDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      CurrencyFormatter.format(
                                        report.cashInDrawer,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w900,
                                        color: AppTheme.primaryDark,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (report.cardSales > 0) ...[
                                const SizedBox(height: 8),
                                _DrawerLineRow(
                                  label: s.t(
                                    'Card Sales (Bank / POS)',
                                    'කාඩ් විකුණුම් (Card)',
                                  ),
                                  amount: CurrencyFormatter.format(
                                    report.cardSales,
                                  ),
                                  valueColor: AppTheme.infoFg,
                                ),
                              ],
                              if (report.qrSales > 0) ...[
                                const SizedBox(height: 8),
                                _DrawerLineRow(
                                  label: s.t(
                                    'LankaQR Sales (Digital)',
                                    'LankaQR විකුණුම් (QR)',
                                  ),
                                  amount: CurrencyFormatter.format(
                                    report.qrSales,
                                  ),
                                  valueColor: const Color(0xFF7C3AED),
                                ),
                              ],
                              if (report.creditSales > 0) ...[
                                const SizedBox(height: 8),
                                _DrawerLineRow(
                                  label: s.t(
                                    'New Credit Sales (Unpaid)',
                                    'අලුතින් දුන් ණය බිල්',
                                  ),
                                  amount: CurrencyFormatter.format(
                                    report.creditSales,
                                  ),
                                  valueColor: AppTheme.dangerFg,
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _shareViaWhatsApp(
                                        context,
                                        ref,
                                        report,
                                        filter,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            const Color(0xFF15803D),
                                        side: const BorderSide(
                                          color: Color(0xFF16A34A),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.chat_rounded,
                                        size: 17,
                                      ),
                                      label: Text(
                                        s.t(
                                          'WhatsApp Summary',
                                          'WhatsApp වාර්තාව',
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    height: 40,
                                    width: 44,
                                    child: OutlinedButton(
                                      onPressed: () => _copySummary(
                                        context,
                                        ref,
                                        report,
                                        filter,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                      ),
                                      child: const Icon(
                                        Icons.copy_rounded,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Secondary KPI Row
                      Row(
                        children: [
                          Expanded(
                            child: _KpiCard(
                              title: s.t('Est. Profit', 'ඇස්තමේන්තු ලාභය'),
                              subtitle: s.t('Net after discounts', 'වට්ටම් අඩුකර'),
                              value:
                                  CurrencyFormatter.format(report.totalProfit),
                              icon: Icons.trending_up_rounded,
                              fgColor: AppTheme.infoFg,
                              bgColor: AppTheme.infoBg,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _KpiCard(
                              title: s.t('Credit Due', 'මුළු හිඟ ණය'),
                              subtitle: s.t('All Customers', 'සියලු Customers'),
                              value: CurrencyFormatter.format(
                                report.totalCreditBalance,
                              ),
                              icon: Icons.menu_book_rounded,
                              fgColor: AppTheme.dangerFg,
                              bgColor: AppTheme.dangerBg,
                            ),
                          ),
                        ],
                      ),

                      // Sales by Cashier Card
                      if (report.cashierBreakdown.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.groups_2_rounded,
                                      color: AppTheme.primaryGreen,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      s.t(
                                        'Sales by Cashier',
                                        'සේවකයින් අනුව විකුණුම්',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ...report.cashierBreakdown.asMap().entries.map((entry) {
                                  final idx = entry.key;
                                  final c = entry.value;
                                  final isOwnerRow =
                                      c.cashierName.toLowerCase() == 'owner';
                                  return Column(
                                    children: [
                                      if (idx > 0)
                                        const Padding(
                                          padding:
                                              EdgeInsets.symmetric(vertical: 8),
                                          child: Divider(height: 1),
                                        ),
                                      Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 17,
                                            backgroundColor: isOwnerRow
                                                ? AppTheme.primaryLight
                                                : AppTheme.warningBg,
                                            child: Icon(
                                              isOwnerRow
                                                  ? Icons.verified_user_rounded
                                                  : Icons.badge_outlined,
                                              size: 16,
                                              color: isOwnerRow
                                                  ? AppTheme.primaryDark
                                                  : AppTheme.warningFg,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        c.cashierName,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 14,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: AppTheme
                                                              .textPrimary,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      '(${c.billCount} ${s.t('bills', 'බිල්')})',
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        color: AppTheme
                                                            .textSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Wrap(
                                                  spacing: 8,
                                                  runSpacing: 2,
                                                  children: [
                                                    Text(
                                                      '${s.t('Cash', 'මුදල්')}: ${CurrencyFormatter.format(c.cashSales)}',
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: AppTheme
                                                            .primaryGreen,
                                                      ),
                                                    ),
                                                    if (c.digitalSales > 0)
                                                      Text(
                                                        'Card/QR: ${CurrencyFormatter.format(c.digitalSales)}',
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color:
                                                              AppTheme.infoFg,
                                                        ),
                                                      ),
                                                    if (c.creditSales > 0)
                                                      Text(
                                                        '${s.t('Credit', 'ණය')}: ${CurrencyFormatter.format(c.creditSales)}',
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color:
                                                              AppTheme.dangerFg,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            CurrencyFormatter.format(
                                              c.totalSales,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.textPrimary,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                      ],

                      // Top Selling Products Card
                      if (report.topProducts.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.emoji_events_rounded,
                                      color: AppTheme.warningFg,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      s.t(
                                        'Top Selling Products',
                                        'වැඩියෙන්ම විකිණුණු භාණ්ඩ',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ...report.topProducts.asMap().entries.map((e) {
                                  final rank = e.key + 1;
                                  final item = e.value;
                                  final maxRev =
                                      report.topProducts.first.totalRevenue;
                                  final ratio = maxRev > 0
                                      ? (item.totalRevenue / maxRev)
                                          .clamp(0.08, 1.0)
                                      : 0.0;
                                  return Padding(
                                    padding: EdgeInsets.only(
                                      bottom:
                                          rank == report.topProducts.length
                                              ? 0
                                              : 12,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 22,
                                              height: 22,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: rank == 1
                                                    ? AppTheme.warningBg
                                                    : AppTheme.primaryLight,
                                                borderRadius:
                                                    BorderRadius.circular(7),
                                              ),
                                              child: Text(
                                                '#$rank',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: rank == 1
                                                      ? AppTheme.warningFg
                                                      : AppTheme.primaryDark,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                item.productName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.textPrimary,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              CurrencyFormatter.format(
                                                item.totalRevenue,
                                              ),
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppTheme.primaryDark,
                                                fontFeatures: [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 5),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                child: LinearProgressIndicator(
                                                  value: ratio,
                                                  minHeight: 6,
                                                  backgroundColor:
                                                      AppTheme.surfaceBg,
                                                  color: AppTheme.primaryGreen,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              '${_formatQty(item.qtySold, item.unit)} ${item.unit}',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppTheme.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 14),

                      // Bill History Quick Access Card
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const BillHistoryScreen(),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryLight,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.receipt_long_rounded,
                                    color: AppTheme.primaryGreen,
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
                                        s.t(
                                          'Bill History',
                                          'පරණ බිල් (Bill History)',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        s.t(
                                          'Search past bills, view items, void/refund, and reprint',
                                          'පරණ බිල් search කරලා නැවත බලන්න, void කරන්න සහ Reprint කරන්න',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppTheme.textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      // Low Stock Alerts Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: AppTheme.warningFg,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                s.t('Low Stock Alerts', 'අඩු තොග අනතුරු ඇඟවීම්'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: report.lowStockProducts.isEmpty
                                  ? AppTheme.primaryLight
                                  : AppTheme.warningBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${report.lowStockProducts.length} ${s.t('items', 'භාණ්ඩ')}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: report.lowStockProducts.isEmpty
                                    ? AppTheme.primaryGreen
                                    : AppTheme.warningFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      if (report.lowStockProducts.isEmpty)
                        Card(
                          color: AppTheme.primaryLight,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color:
                                  AppTheme.primaryGreen.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppTheme.primaryGreen,
                                  size: 26,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    s.t(
                                      'All products have sufficient stock.',
                                      'හැම භාණ්ඩයකම ප්‍රමාණවත් stock තියෙනවා.',
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.primaryDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...report.lowStockProducts.map((p) {
                          final isOut = p.stockQty <= 0;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Card(
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                leading: Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: isOut
                                        ? AppTheme.dangerBg
                                        : AppTheme.warningBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    isOut
                                        ? Icons.remove_shopping_cart_rounded
                                        : Icons.warning_amber_rounded,
                                    color: isOut
                                        ? AppTheme.dangerFg
                                        : AppTheme.warningFg,
                                  ),
                                ),
                                title: Text(
                                  p.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                                ),
                                subtitle: Text(
                                  '${s.t('Left', 'ඉතිරි')}: ${_formatQty(p.stockQty, p.unit)} ${p.unit} • ${s.t('Alert at', 'අනතුරු ඇඟවීම')} ${_formatQty(p.lowStockAlert, p.unit)} ${p.unit}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isOut
                                        ? AppTheme.dangerFg
                                        : AppTheme.warningFg,
                                  ),
                                ),
                                trailing: FilledButton.tonal(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => AddEditProductScreen(
                                          existingProduct: p,
                                        ),
                                      ),
                                    );
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.primaryLight,
                                    foregroundColor: AppTheme.primaryDark,
                                    minimumSize: const Size(0, 36),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: Text(
                                    s.t('Restock', 'Restock'),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _PeriodPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _PeriodPill({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      avatar: icon != null
          ? Icon(
              icon,
              size: 15,
              color: selected ? Colors.white : AppTheme.textSecondary,
            )
          : null,
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      selectedColor: AppTheme.primaryGreen,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : AppTheme.textPrimary,
      ),
      onSelected: (_) => onTap(),
    );
  }
}

class _DrawerLineRow extends StatelessWidget {
  final String label;
  final String amount;
  final Color? valueColor;

  const _DrawerLineRow({
    required this.label,
    required this.amount,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          amount,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: valueColor ?? AppTheme.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _HeroMiniPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeroMiniPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String value;
  final IconData icon;
  final Color fgColor;
  final Color bgColor;

  const _KpiCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.icon,
    required this.fgColor,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: fgColor, size: 20),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: fgColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
