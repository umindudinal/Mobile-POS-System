import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/l10n/app_language_provider.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/forgot_password_screen.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/presentation/shop_switch_screen.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/providers/shop_switch_provider.dart';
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
  String? _checkedUserId;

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

  void _syncAccountGuard(AuthUserInfo? user) {
    if (user == null) {
      if (_checkedUserId != null) {
        _checkedUserId = null;
        Future.microtask(() {
          if (mounted) {
            ref.read(shopSwitchProvider.notifier).resetOnSignOut();
          }
        });
      }
      return;
    }

    if (_checkedUserId != user.id) {
      _checkedUserId = user.id;
      Future.microtask(() {
        if (mounted) {
          ref.read(shopSwitchProvider.notifier).checkAccount(user);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentAuthUserProvider);
    final isPasswordRecovery = ref.watch(passwordRecoveryProvider);
    final pinState = ref.watch(ownerPinProvider);
    final switchState = ref.watch(shopSwitchProvider);

    _syncAccountGuard(user);

    final isVerified =
        !isPasswordRecovery && user != null && switchState.isVerifiedFor(user.id);

    Widget home;
    if (isPasswordRecovery) {
      home = const ForgotPasswordScreen(isRecoveryLinkMode: true);
    } else if (user == null) {
      home = const LoginScreen();
    } else if (isVerified) {
      home = const _MainShell();
    } else {
      home = ShopSwitchScreen(user: user);
    }

    return MaterialApp(
      title: 'Grocery POS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) {
        Widget content = Stack(
          children: [
            ?child,
            if (isVerified && pinState.isLocked)
              const Positioned.fill(child: AppLockScreen()),
          ],
        );

        // On iOS Safari / iPhone PWA, the browser viewport already resizes
        // above the on-screen keyboard while Flutter Web also reports
        // viewInsets.bottom, causing a double-inset clip and large blank gap.
        if (kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
          final mq = MediaQuery.of(context);
          if (mq.viewInsets.bottom > 0) {
            content = MediaQuery(
              data: mq.copyWith(
                viewInsets: mq.viewInsets.copyWith(bottom: 0),
              ),
              child: content,
            );
          }
        }
        return content;
      },
      home: home,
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
    final s = ref.watch(appStringsProvider);
    final switchInfo = ref.watch(
      shopSwitchProvider.select((s) => s.infoMessage),
    );
    if (switchInfo != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(shopSwitchProvider.notifier).clearInfoMessage();
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(switchInfo),
          ),
        );
      });
    }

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
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.point_of_sale_outlined),
              selectedIcon: const Icon(Icons.point_of_sale_rounded),
              label: s.navBilling,
            ),
            NavigationDestination(
              icon: const Icon(Icons.inventory_2_outlined),
              selectedIcon: const Icon(Icons.inventory_2_rounded),
              label: s.navProducts,
            ),
            NavigationDestination(
              icon: const Icon(Icons.menu_book_outlined),
              selectedIcon: const Icon(Icons.menu_book_rounded),
              label: s.navCreditBook,
            ),
            NavigationDestination(
              icon: const Icon(Icons.bar_chart_outlined),
              selectedIcon: const Icon(Icons.bar_chart_rounded),
              label: s.navReports,
            ),
          ],
        ),
      ),
    );
  }
}
