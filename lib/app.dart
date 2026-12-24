import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/billing/presentation/billing_screen.dart';
import 'features/credit_ledger/presentation/customers_screen.dart';
import 'features/products/presentation/products_screen.dart';
import 'features/reports/presentation/daily_report_screen.dart';
import 'features/reports/providers/reports_provider.dart';
import 'features/settings/providers/owner_pin_provider.dart';
import 'shared/widgets/app_lock_screen.dart';

class GroceryPosApp extends ConsumerStatefulWidget {
  const GroceryPosApp({super.key});

  @override
  ConsumerState<GroceryPosApp> createState() => _GroceryPosAppState();
}

class _GroceryPosAppState extends ConsumerState<GroceryPosApp>
    with WidgetsBindingObserver {
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backgroundedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final pausedAt = _backgroundedAt;
      _backgroundedAt = null;
      if (pausedAt != null) {
        ref.read(ownerPinProvider.notifier).lockIfTimedOut(pausedAt);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentAuthUserProvider);
    final pinState = ref.watch(ownerPinProvider);

    return MaterialApp(
      title: 'Grocery POS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) {
        return Stack(
          children: [
            ?child,
            if (user != null && pinState.isLocked)
              const Positioned.fill(child: AppLockScreen()),
          ],
        );
      },
      home: user != null ? const _MainShell() : const LoginScreen(),
    );
  }
}

class _MainShell extends ConsumerStatefulWidget {
  const _MainShell();

  @override
  ConsumerState<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<_MainShell> {
  int _selectedIndex = 0;
  final Set<int> _visitedTabs = {0};

  Widget _buildTab(int index) {
    if (!_visitedTabs.contains(index)) {
      return const SizedBox.shrink();
    }
    switch (index) {
      case 0:
        return const BillingScreen();
      case 1:
        return const ProductsScreen();
      case 2:
        return const CustomersScreen();
      case 3:
        return const DailyReportScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  void _onTabSelected(int index) {
    setState(() {
      _selectedIndex = index;
      _visitedTabs.add(index);
    });
    if (index == 3) {
      ref.invalidate(dailyReportProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: List.generate(4, _buildTab),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: AppTheme.borderSubtle, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _onTabSelected,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.point_of_sale_outlined),
              selectedIcon: Icon(Icons.point_of_sale_rounded),
              label: 'Billing',
            ),
            NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2_rounded),
              label: 'Products',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: 'ණය පොත',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart_rounded),
              label: 'Reports',
            ),
          ],
        ),
      ),
    );
  }
}
