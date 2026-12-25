import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../providers/auth_provider.dart';

enum _ForgotStep { enterEmail, verifyCode, setNewPassword }

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  final String? initialEmail;

  const ForgotPasswordScreen({super.key, this.initialEmail});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _codeFormKey = GlobalKey<FormState>();
  final _passFormKey = GlobalKey<FormState>();

  late final TextEditingController _emailCtrl;
  final _codeCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  _ForgotStep _step = _ForgotStep.enterEmail;
  bool _isBusy = false;
  bool _obscurePassword = true;
  bool _showOtpEntry = false;
  String? _errorMessage;
  String? _infoMessage;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail?.trim() ?? '');
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown--);
      }
    });
  }

  Future<void> _sendResetEmail({bool isResend = false}) async {
    if (!isResend && !_emailFormKey.currentState!.validate()) return;
    if (_isBusy) return;

    final s = ref.read(appStringsProvider);
    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      await ref.read(authServiceProvider).sendPasswordReset(_emailCtrl.text);
      if (!mounted) return;
      _startCooldown();
      setState(() {
        _step = _ForgotStep.verifyCode;
        _infoMessage = s.t(
          'Password reset link sent to ${_emailCtrl.text.trim()}. Open your inbox and click "Reset password".',
          '${_emailCtrl.text.trim()} වෙත reset link එක යැව්වා. Inbox එක open කරලා "Reset password" click කරන්න.',
        );
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = AuthService.friendlyError(e, isSi: s.isSi);
        });
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _verifyCode() async {
    if (!_codeFormKey.currentState!.validate() || _isBusy) return;
    final s = ref.read(appStringsProvider);

    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      // Mark recovery pending so GroceryPosApp does not bypass straight to POS
      // when Supabase emits a signed-in recovery session.
      ref.read(passwordRecoveryProvider.notifier).markRecoveryPending();
      await ref.read(authServiceProvider).verifyRecoveryCode(
            email: _emailCtrl.text,
            code: _codeCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _step = _ForgotStep.setNewPassword;
        _infoMessage = s.t(
          'Code verified! Enter your new password below.',
          'Code එක තහවුරු වුණා! පහතින් අලුත් Password එක ඇතුළත් කරන්න.',
        );
      });
    } catch (e) {
      ref.read(passwordRecoveryProvider.notifier).clear();
      if (mounted) {
        setState(() {
          _errorMessage = AuthService.friendlyError(e, isSi: s.isSi);
        });
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _saveNewPassword() async {
    if (!_passFormKey.currentState!.validate() || _isBusy) return;
    final s = ref.read(appStringsProvider);

    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      await ref.read(authServiceProvider).updatePassword(_newPassCtrl.text);
      ref.read(passwordRecoveryProvider.notifier).clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            s.t(
              'Password updated successfully!',
              'Password එක සාර්ථකව වෙනස් කළා!',
            ),
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = AuthService.friendlyError(e, isSi: s.isSi);
        });
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  int get _stepIndex {
    switch (_step) {
      case _ForgotStep.enterEmail:
        return 0;
      case _ForgotStep.verifyCode:
        return 1;
      case _ForgotStep.setNewPassword:
        return 2;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('Forgot Password', 'Password අමතක වුණාද?')),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Step indicator
                  _StepProgressBar(
                    currentStep: _stepIndex,
                    labels: [
                      s.t('Email', 'Email'),
                      s.t('Verify', 'තහවුරු කරන්න'),
                      s.t('New Password', 'නව Password'),
                    ],
                  ),
                  const SizedBox(height: 18),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                color: AppTheme.primaryLight,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Icon(
                                _step == _ForgotStep.enterEmail
                                    ? Icons.mark_email_read_outlined
                                    : _step == _ForgotStep.verifyCode
                                        ? Icons.pin_outlined
                                        : Icons.lock_reset_rounded,
                                size: 30,
                                color: AppTheme.primaryGreen,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _step == _ForgotStep.enterEmail
                                ? s.t(
                                    'Reset Your Password',
                                    'Password එක Reset කරන්න',
                                  )
                                : _step == _ForgotStep.verifyCode
                                    ? s.t(
                                        'Check Your Email',
                                        'ඔබේ Email Inbox බලන්න',
                                      )
                                    : s.t(
                                        'Create New Password',
                                        'නව Password එකක් සාදන්න',
                                      ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _step == _ForgotStep.enterEmail
                                ? s.t(
                                    'Enter your shop account email address. We will send you a password reset link.',
                                    'ඔබේ කඩේ account email ලිපිනය ඇතුළත් කරන්න. අපි password reset link එකක් email කරන්නම්.',
                                  )
                                : _step == _ForgotStep.verifyCode
                                    ? s.t(
                                        'Open the email we sent to ${_emailCtrl.text.trim()} and click "Reset password". You will be brought back here to set a new password.',
                                        '${_emailCtrl.text.trim()} වෙත එවපු email එකේ "Reset password" link එක click කරන්න. එවිට නව Password එක දාන්න මෙතනටම එනවා.',
                                      )
                                    : s.t(
                                        'Choose a strong new password with at least 6 characters.',
                                        'අවම වශයෙන් අකුරු 6ක නව Password එකක් තෝරන්න.',
                                      ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                              height: 1.4,
                            ),
                          ),

                          const SizedBox(height: 18),

                          if (_errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.dangerBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: AppTheme.dangerFg,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _errorMessage!,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.dangerFg,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          if (_infoMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryLight,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.check_circle_outline_rounded,
                                    color: AppTheme.primaryGreen,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _infoMessage!,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.primaryDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          if (_step == _ForgotStep.enterEmail)
                            Form(
                              key: _emailFormKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  TextFormField(
                                    controller: _emailCtrl,
                                    keyboardType: TextInputType.emailAddress,
                                    autofocus: _emailCtrl.text.isEmpty,
                                    decoration: InputDecoration(
                                      labelText: s.t('Email Address', 'Email ලිපිනය'),
                                      hintText: 'shop@example.com',
                                      prefixIcon:
                                          const Icon(Icons.email_outlined),
                                    ),
                                    validator: (v) {
                                      final val = v?.trim() ?? '';
                                      if (val.isEmpty || !val.contains('@')) {
                                        return s.t(
                                          'Enter a valid email address',
                                          'වලංගු Email ලිපිනයක් ඇතුළත් කරන්න',
                                        );
                                      }
                                      return null;
                                    },
                                    onFieldSubmitted: (_) => _sendResetEmail(),
                                  ),
                                  const SizedBox(height: 18),
                                  PrimaryButton(
                                    label: s.t(
                                      'Send Reset Email',
                                      'Reset Email යවන්න',
                                    ),
                                    icon: Icons.send_rounded,
                                    isLoading: _isBusy,
                                    onPressed: () => _sendResetEmail(),
                                  ),
                                ],
                              ),
                            )
                          else if (_step == _ForgotStep.verifyCode)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppTheme.borderSubtle,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.t('Next steps:', 'ඊළඟ පියවර:'),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        s.t(
                                          '1. Open your email app (check Spam if not in Inbox).\n'
                                              '2. Click the "Reset password" link.\n'
                                              '3. Enter your new password when the app opens.',
                                          '1. ඔබේ Email inbox එක (නැත්නම් Spam folder එක) බලන්න.\n'
                                              '2. එහි ඇති "Reset password" link එක click කරන්න.\n'
                                              '3. App එක open වුණාම නව Password එක ඇතුළත් කරන්න.',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppTheme.textSecondary,
                                          height: 1.45,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                OutlinedButton.icon(
                                  onPressed: (_isBusy || _resendCooldown > 0)
                                      ? null
                                      : () => _sendResetEmail(isResend: true),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize:
                                        const Size(double.infinity, 46),
                                  ),
                                  icon: const Icon(Icons.refresh_rounded,
                                      size: 18),
                                  label: Text(
                                    _resendCooldown > 0
                                        ? s.t(
                                            'Resend Email (${_resendCooldown}s)',
                                            'නැවත යවන්න (${_resendCooldown}s)',
                                          )
                                        : s.t(
                                            'Resend Reset Email',
                                            'Reset Email නැවත යවන්න',
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    TextButton(
                                      onPressed: _isBusy
                                          ? null
                                          : () {
                                              setState(() {
                                                _step = _ForgotStep.enterEmail;
                                                _errorMessage = null;
                                                _infoMessage = null;
                                              });
                                            },
                                      child: Text(
                                        s.t('Change Email', 'Email වෙනස් කරන්න'),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _isBusy
                                          ? null
                                          : () => setState(
                                                () => _showOtpEntry =
                                                    !_showOtpEntry,
                                              ),
                                      child: Text(
                                        _showOtpEntry
                                            ? s.t('Hide Code', 'Code සඟවන්න')
                                            : s.t(
                                                'Have a code?',
                                                'Code එකක් තියෙනවද?',
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_showOtpEntry) ...[
                                  const Divider(height: 20),
                                  Form(
                                    key: _codeFormKey,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        TextFormField(
                                          controller: _codeCtrl,
                                          keyboardType: TextInputType.number,
                                          autofocus: true,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 4,
                                          ),
                                          decoration: InputDecoration(
                                            labelText: s.t(
                                              'Recovery Code (OTP)',
                                              'Recovery Code එක',
                                            ),
                                            hintText: '123456',
                                            prefixIcon:
                                                const Icon(Icons.key_rounded),
                                          ),
                                          validator: (v) {
                                            final val = v?.trim() ?? '';
                                            if (val.length < 6) {
                                              return s.t(
                                                'Enter the recovery code from your email',
                                                'Email එකේ ආපු recovery code එක ඇතුළත් කරන්න',
                                              );
                                            }
                                            return null;
                                          },
                                          onFieldSubmitted: (_) =>
                                              _verifyCode(),
                                        ),
                                        const SizedBox(height: 12),
                                        PrimaryButton(
                                          label: s.t(
                                            'Verify Code',
                                            'Code තහවුරු කරන්න',
                                          ),
                                          icon: Icons.verified_outlined,
                                          isLoading: _isBusy,
                                          onPressed: _verifyCode,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            )
                          else
                            Form(
                              key: _passFormKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  TextFormField(
                                    controller: _newPassCtrl,
                                    obscureText: _obscurePassword,
                                    autofocus: true,
                                    decoration: InputDecoration(
                                      labelText:
                                          s.t('New Password', 'නව Password'),
                                      prefixIcon:
                                          const Icon(Icons.lock_outline),
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                        ),
                                        onPressed: () => setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        ),
                                      ),
                                    ),
                                    validator: (v) {
                                      if (v == null || v.length < 6) {
                                        return s.t(
                                          'Password must be at least 6 characters',
                                          'Password එක අවම අකුරු 6ක් විය යුතුයි',
                                        );
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _confirmPassCtrl,
                                    obscureText: _obscurePassword,
                                    decoration: InputDecoration(
                                      labelText: s.t(
                                        'Confirm New Password',
                                        'නව Password නැවත ඇතුළත් කරන්න',
                                      ),
                                      prefixIcon:
                                          const Icon(Icons.lock_reset_outlined),
                                    ),
                                    validator: (v) {
                                      if (v != _newPassCtrl.text) {
                                        return s.t(
                                          'Passwords do not match',
                                          'Password දෙක සමාන නෑ',
                                        );
                                      }
                                      return null;
                                    },
                                    onFieldSubmitted: (_) => _saveNewPassword(),
                                  ),
                                  const SizedBox(height: 18),
                                  PrimaryButton(
                                    label: s.t(
                                      'Update Password',
                                      'Password Update කරන්න',
                                    ),
                                    icon: Icons.check_circle_outline_rounded,
                                    isLoading: _isBusy,
                                    onPressed: _saveNewPassword,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepProgressBar extends StatelessWidget {
  final int currentStep;
  final List<String> labels;

  const _StepProgressBar({
    required this.currentStep,
    required this.labels,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(labels.length, (index) {
        final isDone = index < currentStep;
        final isActive = index == currentStep;
        final color = (isDone || isActive)
            ? AppTheme.primaryGreen
            : AppTheme.borderSubtle;

        return Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 3,
                      color: index == 0
                          ? Colors.transparent
                          : (isDone || isActive
                              ? AppTheme.primaryGreen
                              : AppTheme.borderSubtle),
                    ),
                  ),
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDone
                          ? AppTheme.primaryGreen
                          : isActive
                              ? AppTheme.primaryLight
                              : Colors.white,
                      border: Border.all(color: color, width: 2),
                    ),
                    child: Center(
                      child: isDone
                          ? const Icon(
                              Icons.check_rounded,
                              size: 15,
                              color: Colors.white,
                            )
                          : Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: isActive
                                    ? AppTheme.primaryDark
                                    : AppTheme.textSecondary,
                              ),
                            ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 3,
                      color: index == labels.length - 1
                          ? Colors.transparent
                          : (isDone
                              ? AppTheme.primaryGreen
                              : AppTheme.borderSubtle),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                labels[index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive
                      ? AppTheme.primaryDark
                      : AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
