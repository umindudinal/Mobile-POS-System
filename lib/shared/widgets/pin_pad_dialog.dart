import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_language_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/settings/providers/owner_pin_provider.dart';

class PinPadDialog {
  /// Prompts the owner for their 4-digit PIN and unlocks Owner Mode on success.
  /// Returns `true` if unlocked (or if PIN is not enabled), `false` if cancelled.
  static Future<bool> showVerify(
    BuildContext context,
    WidgetRef ref, {
    String title = 'Owner PIN',
    String? subtitle,
    bool unlockSession = true,
  }) async {
    final pinState = ref.read(ownerPinProvider);
    if (!pinState.isEnabled) return true;

    final s = ref.read(appStringsProvider);
    final effectiveSubtitle = subtitle ??
        s.t(
          'Enter your 4-digit Owner PIN to continue',
          'ඉදිරියට යාමට 4-digit Owner PIN එක ඇතුළත් කරන්න',
        );

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _VerifyPinDialog(
        title: title,
        subtitle: effectiveSubtitle,
        unlockSession: unlockSession,
      ),
    );
    return result == true;
  }

  /// 2-step flow: Enter a new 4-digit PIN and confirm it.
  /// Returns the confirmed 4-digit PIN string, or `null` if cancelled.
  static Future<String?> showCreate(
    BuildContext context, {
    String title = 'Set Owner PIN',
  }) async {
    return showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _CreatePinDialog(title: title),
    );
  }
}

class _VerifyPinDialog extends ConsumerStatefulWidget {
  final String title;
  final String subtitle;
  final bool unlockSession;

  const _VerifyPinDialog({
    required this.title,
    required this.subtitle,
    required this.unlockSession,
  });

  @override
  ConsumerState<_VerifyPinDialog> createState() => _VerifyPinDialogState();
}

class _VerifyPinDialogState extends ConsumerState<_VerifyPinDialog> {
  String _pin = '';
  String? _error;

  void _onDigit(String digit) {
    if (_pin.length >= 4) return;
    setState(() {
      _error = null;
      _pin += digit;
    });
    if (_pin.length == 4) {
      final notifier = ref.read(ownerPinProvider.notifier);
      final ok = widget.unlockSession
          ? notifier.unlockWithPin(_pin)
          : notifier.verifyPin(_pin);
      if (ok) {
        Navigator.pop(context, true);
      } else {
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

  Future<void> _forgotPinFlow() async {
    final user = ref.read(currentAuthUserProvider);
    if (user == null || user.email.isEmpty) {
      setState(() {
        _error = 'Account email හමුවුණේ නෑ.';
      });
      return;
    }

    final passCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text(
          'Reset Owner PIN',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PIN එක අමතක නම්, ඔබේ Shop Account (${user.email}) password එක ඇතුළත් කරලා PIN Lock එක reset කරන්න.',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passCtrl,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Account Password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Verify & Reset PIN'),
          ),
        ],
      ),
    );

    final password = passCtrl.text;
    passCtrl.dispose();

    if (confirm != true || password.isEmpty) return;

    try {
      await ref.read(authServiceProvider).signIn(
            email: user.email,
            password: password,
          );
      await ref.read(ownerPinProvider.notifier).disablePin();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text('Owner PIN reset කළා! Settings වලින් අලුත් PIN එකක් දාන්න.'),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AuthService.friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      content: SizedBox(
        width: 300,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.lock_rounded,
                  color: AppTheme.primaryGreen,
                  size: 26,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              _PinDots(length: _pin.length, hasError: _error != null),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.dangerFg,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              _NumericKeypad(
                onDigit: _onDigit,
                onBackspace: _onBackspace,
                onClear: _onClear,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _forgotPinFlow,
                    child: const Text(
                      'Forgot PIN?',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreatePinDialog extends StatefulWidget {
  final String title;

  const _CreatePinDialog({required this.title});

  @override
  State<_CreatePinDialog> createState() => _CreatePinDialogState();
}

class _CreatePinDialogState extends State<_CreatePinDialog> {
  String _firstPin = '';
  String _currentInput = '';
  bool _isConfirmStep = false;
  String? _error;

  void _onDigit(String digit) {
    if (_currentInput.length >= 4) return;
    setState(() {
      _error = null;
      _currentInput += digit;
    });

    if (_currentInput.length == 4) {
      if (!_isConfirmStep) {
        setState(() {
          _firstPin = _currentInput;
          _currentInput = '';
          _isConfirmStep = true;
        });
      } else {
        if (_currentInput == _firstPin) {
          Navigator.pop(context, _currentInput);
        } else {
          setState(() {
            _error = 'PIN දෙක සමාන නෑ. නැවත මුල සිට ඇතුළත් කරන්න.';
            _firstPin = '';
            _currentInput = '';
            _isConfirmStep = false;
          });
        }
      }
    }
  }

  void _onBackspace() {
    if (_currentInput.isEmpty) return;
    setState(() {
      _error = null;
      _currentInput = _currentInput.substring(0, _currentInput.length - 1);
    });
  }

  void _onClear() {
    setState(() {
      _error = null;
      _currentInput = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      content: SizedBox(
        width: 300,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _isConfirmStep
                      ? Icons.verified_user_rounded
                      : Icons.pin_outlined,
                  color: AppTheme.primaryGreen,
                  size: 26,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _isConfirmStep ? 'Confirm PIN' : widget.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _isConfirmStep
                    ? 'තහවුරු කිරීමට ඒ 4-digit PIN එකම නැවත ඇතුළත් කරන්න'
                    : 'නව 4-digit Owner PIN එකක් තෝරන්න',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              _PinDots(length: _currentInput.length, hasError: _error != null),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.dangerFg,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              _NumericKeypad(
                onDigit: _onDigit,
                onBackspace: _onBackspace,
                onClear: _onClear,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinDots extends StatelessWidget {
  final int length;
  final bool hasError;

  const _PinDots({required this.length, required this.hasError});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (i) {
        final filled = i < length;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          margin: const EdgeInsets.symmetric(horizontal: 8),
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled
                ? (hasError ? AppTheme.dangerFg : AppTheme.primaryGreen)
                : Colors.transparent,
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
    );
  }
}

class _NumericKeypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  const _NumericKeypad({
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    Widget keyButton(String label, {VoidCallback? onTap, Widget? icon}) {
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
                height: 52,
                child: Center(
                  child: icon ??
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 20,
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
        Row(children: [keyButton('1'), keyButton('2'), keyButton('3')]),
        Row(children: [keyButton('4'), keyButton('5'), keyButton('6')]),
        Row(children: [keyButton('7'), keyButton('8'), keyButton('9')]),
        Row(
          children: [
            keyButton(
              'C',
              onTap: onClear,
              icon: const Text(
                'Clear',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
            keyButton('0'),
            keyButton(
              'del',
              onTap: onBackspace,
              icon: const Icon(
                Icons.backspace_outlined,
                size: 20,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
