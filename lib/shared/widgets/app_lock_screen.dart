import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_language_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/settings/providers/owner_pin_provider.dart';
import '../../features/settings/providers/shop_settings_provider.dart';

/// Full-screen PIN lock overlay that protects the entire POS when locked
/// (on app startup, manual lock, or after background/screen-off timeout).
class AppLockScreen extends ConsumerStatefulWidget {
  const AppLockScreen({super.key});

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends ConsumerState<AppLockScreen> {
  String _pin = '';
  String? _error;
  bool _showForgotMode = false;
  bool _isResetting = false;
  final _passCtrl = TextEditingController();

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  void _onDigit(String digit) {
    if (_pin.length >= 4) return;
    setState(() {
      _error = null;
      _pin += digit;
    });
    if (_pin.length == 4) {
      final ok = ref.read(ownerPinProvider.notifier).unlockWithPin(_pin);
      if (!ok) {
        final s = ref.read(appStringsProvider);
        setState(() {
          _error = s.t(
            'Incorrect PIN. Please try again.',
            'PIN එක වැරදියි. නැවත උත්සාහ කරන්න.',
          );
          _pin = '';
        });
      }
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() {
      _error = null;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  void _onClear() {
    setState(() {
      _error = null;
      _pin = '';
    });
  }

  Future<void> _submitPinReset() async {
    final s = ref.read(appStringsProvider);
    final user = ref.read(currentAuthUserProvider);
    if (user == null || user.email.isEmpty) {
      setState(() => _error = s.t('Account email not found.', 'Account email හමුවුණේ නෑ.'));
      return;
    }
    final password = _passCtrl.text;
    if (password.isEmpty) {
      setState(() => _error = s.t('Enter your account password.', 'Account password එක ඇතුළත් කරන්න.'));
      return;
    }

    setState(() {
      _isResetting = true;
      _error = null;
    });

    try {
      await ref.read(authServiceProvider).signIn(
            email: user.email,
            password: password,
          );
      await ref.read(ownerPinProvider.notifier).disablePin();
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              s.t(
                'POS PIN reset! Set a new PIN in Settings.',
                'POS PIN reset කළා! Settings වලින් අලුත් PIN එකක් දාන්න.',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AuthService.friendlyError(e);
          _isResetting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final shop = ref.watch(shopSettingsProvider);
    final logoBytes = shop.logoBytes;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppTheme.surfaceBg,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Shop logo or lock badge
                    Container(
                      width: 72,
                      height: 72,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: logoBytes != null
                            ? Colors.white
                            : AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppTheme.primaryGreen.withValues(alpha: 0.25),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.primaryGreen.withValues(alpha: 0.12),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: logoBytes != null
                          ? Image.memory(logoBytes, fit: BoxFit.cover)
                          : const Icon(
                              Icons.lock_rounded,
                              size: 36,
                              color: AppTheme.primaryGreen,
                            ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      shop.shopName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _showForgotMode
                          ? s.t(
                              'Enter your Shop Account password to reset PIN',
                              'PIN එක reset කිරීමට Shop Account password එක ඇතුළත් කරන්න',
                            )
                          : s.t(
                              'Enter your 4-digit PIN to unlock POS',
                              'POS එක unlock කිරීමට 4-digit PIN එක ඇතුළත් කරන්න',
                            ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 22),

                    if (_showForgotMode) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (ref.watch(currentAuthUserProvider)?.email !=
                                  null) ...[
                                Text(
                                  ref.watch(currentAuthUserProvider)!.email,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              TextField(
                                controller: _passCtrl,
                                obscureText: true,
                                autofocus: true,
                                enabled: !_isResetting,
                                decoration: InputDecoration(
                                  labelText: s.t('Account Password', 'Account මුරපදය'),
                                  prefixIcon: const Icon(Icons.lock_outline),
                                ),
                                onSubmitted: (_) => _submitPinReset(),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.dangerFg,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed:
                                    _isResetting ? null : _submitPinReset,
                                child: _isResetting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(s.t('Verify & Reset PIN', 'තහවුරු කර PIN Reset කරන්න')),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: _isResetting
                                    ? null
                                    : () {
                                        setState(() {
                                          _showForgotMode = false;
                                          _error = null;
                                          _passCtrl.clear();
                                        });
                                      },
                                child: Text(s.t('Back to PIN', 'ආපසු PIN වෙත')),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      // 4 PIN Dots
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(4, (i) {
                          final filled = i < _pin.length;
                          final hasError = _error != null;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            margin: const EdgeInsets.symmetric(horizontal: 9),
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: filled
                                  ? (hasError
                                      ? AppTheme.dangerFg
                                      : AppTheme.primaryGreen)
                                  : Colors.white,
                              border: Border.all(
                                color: hasError
                                    ? AppTheme.dangerFg
                                    : filled
                                        ? AppTheme.primaryGreen
                                        : AppTheme.borderSubtle,
                                width: 2,
                              ),
                            ),
                          );
                        }),
                      ),

                      const SizedBox(height: 10),
                      SizedBox(
                        height: 20,
                        child: _error != null
                            ? Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.dangerFg,
                                ),
                              )
                            : null,
                      ),

                      const SizedBox(height: 14),

                      // Keypad Card
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: _LockKeypad(
                            onDigit: _onDigit,
                            onBackspace: _onBackspace,
                            onClear: _onClear,
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _showForgotMode = true;
                            _error = null;
                            _pin = '';
                          });
                        },
                        icon: const Icon(Icons.help_outline_rounded, size: 17),
                        label: Text(s.t('Forgot PIN?', 'PIN එක අමතකද?')),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LockKeypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  const _LockKeypad({
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    Widget key(String label, {VoidCallback? onTap, Widget? child}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Material(
            color: AppTheme.surfaceBg,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: onTap ?? () => onDigit(label),
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 56,
                child: Center(
                  child: child ??
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(children: [key('1'), key('2'), key('3')]),
        Row(children: [key('4'), key('5'), key('6')]),
        Row(children: [key('7'), key('8'), key('9')]),
        Row(
          children: [
            key(
              'C',
              onTap: onClear,
              child: const Text(
                'Clear',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
            key('0'),
            key(
              'del',
              onTap: onBackspace,
              child: const Icon(
                Icons.backspace_outlined,
                size: 22,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
