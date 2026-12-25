import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../providers/auth_provider.dart';

/// Two-step Forgot Password & Reset Password screen:
/// 1) Request a 6-digit recovery code (OTP) via email (Supabase + Gmail SMTP)
/// 2) Verify the 6-digit code and set a new password right inside the app.
///
/// When [isRecoveryLinkMode] is true (opened via an email recovery link
/// `AuthChangeEvent.passwordRecovery`), it goes straight to setting the new
/// password for the active recovery session.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  final String? initialEmail;
  final bool isRecoveryLinkMode;

  const ForgotPasswordScreen({
    super.key,
    this.initialEmail,
    this.isRecoveryLinkMode = false,
  });

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();

  late final TextEditingController _emailCtrl;
  final _otpCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _codeSent = false;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail ?? '');
    if (widget.isRecoveryLinkMode) {
      _codeSent = true;
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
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

  Future<void> _sendResetCode() async {
    if (!_codeSent && !_emailFormKey.currentState!.validate()) return;
    if (_isSubmitting) return;

    final s = ref.read(appStringsProvider);
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _errorMessage = s.t(
          'Enter a valid email address.',
          'වලංගු Email ලිපිනයක් ඇතුළත් කරන්න.',
        );
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      await ref.read(authServiceProvider).sendPasswordReset(email);
      if (mounted) {
        setState(() {
          _codeSent = true;
          _infoMessage = s.t(
            'Reset code sent to $email. Check your inbox (and Spam folder).',
            '$email වෙත Reset Code එක යැව්වා. ඔබේ Inbox (හෝ Spam) පරීක්ෂා කරන්න.',
          );
        });
        _startCooldown();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = AuthService.friendlyError(e, isSi: s.isSi);
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitNewPassword() async {
    if (!_resetFormKey.currentState!.validate() || _isSubmitting) return;

    final s = ref.read(appStringsProvider);
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final recoveryNotifier = ref.read(passwordRecoveryProvider.notifier);

    try {
      if (widget.isRecoveryLinkMode) {
        await ref.read(authServiceProvider).updatePassword(_passwordCtrl.text);
        recoveryNotifier.clearRecovery();
        if (mounted) {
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
        }
      } else {
        // Keep the app in recovery mode while verifyOTP establishes a session,
        // so the screen does not jump away before updateUser finishes.
        recoveryNotifier.startRecovery();
        await ref.read(authServiceProvider).verifyRecoveryOtpAndResetPassword(
              email: _emailCtrl.text.trim(),
              otp: _otpCtrl.text.trim(),
              newPassword: _passwordCtrl.text,
            );
        recoveryNotifier.clearRecovery();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTheme.primaryGreen,
              content: Text(
                s.t(
                  'Password reset successful! You are now signed in.',
                  'Password reset සාර්ථකයි! ඔබ දැන් POS වෙත පිවිසී ඇත.',
                ),
              ),
            ),
          );
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    } catch (e) {
      // If OTP verification failed before any session existed, exit recovery
      // mode so LoginScreen stays underneath cleanly.
      final activeUser = ref.read(currentAuthUserProvider);
      if (!widget.isRecoveryLinkMode && activeUser == null) {
        recoveryNotifier.clearRecovery();
      }
      if (mounted) {
        setState(() {
          _errorMessage = AuthService.friendlyError(e, isSi: s.isSi);
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _cancelRecoveryLinkMode() async {
    ref.read(passwordRecoveryProvider.notifier).clearRecovery();
    try {
      await ref.read(authServiceProvider).signOut();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final isLinkMode = widget.isRecoveryLinkMode;
    final activeEmail = isLinkMode
        ? (ref.watch(currentAuthUserProvider)?.email ?? '')
        : _emailCtrl.text.trim();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !isLinkMode,
        title: Text(
          isLinkMode
              ? s.t('Set New Password', 'නව Password එක දාන්න')
              : s.t('Reset Password', 'Password Reset කරන්න'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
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
                            _codeSent
                                ? Icons.mark_email_read_outlined
                                : Icons.lock_reset_rounded,
                            size: 30,
                            color: AppTheme.primaryGreen,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        isLinkMode
                            ? s.t('Create a New Password', 'නව මුරපදයක් සාදන්න')
                            : _codeSent
                                ? s.t(
                                    'Enter Reset Code & New Password',
                                    'Reset Code සහ නව Password ඇතුළත් කරන්න',
                                  )
                                : s.t(
                                    'Forgot Your Password?',
                                    'Password එක අමතක වුණාද?',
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
                        isLinkMode
                            ? s.t(
                                activeEmail.isNotEmpty
                                    ? 'Set a new password for $activeEmail.'
                                    : 'Enter a new password for your shop account.',
                                activeEmail.isNotEmpty
                                    ? '$activeEmail ගිණුම සඳහා නව password එකක් ඇතුළත් කරන්න.'
                                    : 'ඔබේ කඩේ ගිණුම සඳහා නව password එකක් ඇතුළත් කරන්න.',
                              )
                            : _codeSent
                                ? s.t(
                                    'Enter the reset code sent to $activeEmail and choose a new password.',
                                    '$activeEmail වෙත එවූ Reset Code එක සහ අලුත් password එක ඇතුළත් කරන්න.',
                                  )
                                : s.t(
                                    'Enter your shop account email. We will send a password reset code to your inbox.',
                                    'ඔබේ කඩේ account email ලිපිනය ඇතුළත් කරන්න. Password reset code එකක් ඔබේ email එකට එවනු ඇත.',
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

                      if (!_codeSent) ...[
                        Form(
                          key: _emailFormKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.email],
                                decoration: InputDecoration(
                                  labelText: s.t('Email Address', 'Email ලිපිනය'),
                                  hintText: 'shop@example.com',
                                  prefixIcon: const Icon(Icons.email_outlined),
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
                              ),
                              const SizedBox(height: 18),
                              PrimaryButton(
                                label: s.t('Send Reset Code', 'Reset Code යවන්න'),
                                icon: Icons.send_rounded,
                                isLoading: _isSubmitting,
                                onPressed: _sendResetCode,
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: _isSubmitting
                                    ? null
                                    : () {
                                        if (_emailFormKey.currentState!
                                            .validate()) {
                                          setState(() {
                                            _codeSent = true;
                                            _errorMessage = null;
                                            _infoMessage = null;
                                          });
                                        }
                                      },
                                child: Text(
                                  s.t(
                                    'Already have a reset code? Enter it',
                                    'Reset code එක දැනටමත් තියෙනවාද? මෙතනින් දාන්න',
                                  ),
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        if (!isLinkMode) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.borderSubtle),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.email_outlined,
                                  size: 18,
                                  color: AppTheme.primaryGreen,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    activeEmail,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : () {
                                          setState(() {
                                            _codeSent = false;
                                            _errorMessage = null;
                                            _infoMessage = null;
                                          });
                                        },
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  child: Text(s.t('Change', 'වෙනස් කරන්න')),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        Form(
                          key: _resetFormKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (!isLinkMode) ...[
                                TextFormField(
                                  controller: _otpCtrl,
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(8),
                                  ],
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 4,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                  decoration: InputDecoration(
                                    labelText: s.t(
                                      'Reset Code (OTP)',
                                      'Reset Code එක (OTP)',
                                    ),
                                    hintText: '00000000',
                                    prefixIcon: const Icon(Icons.pin_outlined),
                                  ),
                                  validator: (v) {
                                    final code = v?.trim() ?? '';
                                    if (code.length < 6) {
                                      return s.t(
                                        'Enter the reset code from your email',
                                        'Email එකට ආපු Reset Code එක ඇතුළත් කරන්න',
                                      );
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
                              ],
                              TextFormField(
                                controller: _passwordCtrl,
                                obscureText: _obscurePassword,
                                autofillHints: const [AutofillHints.newPassword],
                                decoration: InputDecoration(
                                  labelText: s.t('New Password', 'නව මුරපදය (New Password)'),
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                    onPressed: () => setState(
                                      () => _obscurePassword = !_obscurePassword,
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
                                controller: _confirmPasswordCtrl,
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
                                  if (v != _passwordCtrl.text) {
                                    return s.t(
                                      'Passwords do not match',
                                      'Password දෙක සමාන නෑ',
                                    );
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 18),
                              PrimaryButton(
                                label: isLinkMode
                                    ? s.t('Update Password', 'Password Update කරන්න')
                                    : s.t('Reset Password', 'Password Reset කරන්න'),
                                icon: Icons.check_circle_outline_rounded,
                                isLoading: _isSubmitting,
                                onPressed: _submitNewPassword,
                              ),
                              const SizedBox(height: 10),
                              if (!isLinkMode)
                                TextButton.icon(
                                  onPressed:
                                      (_isSubmitting || _resendCooldown > 0)
                                          ? null
                                          : _sendResetCode,
                                  icon: const Icon(Icons.refresh_rounded,
                                      size: 17),
                                  label: Text(
                                    _resendCooldown > 0
                                        ? s.t(
                                            'Resend code in ${_resendCooldown}s',
                                            'තත්පර $_resendCooldown කින් නැවත යවන්න',
                                          )
                                        : s.t(
                                            'Resend Reset Code',
                                            'Reset Code නැවත යවන්න',
                                          ),
                                  ),
                                )
                              else
                                TextButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : _cancelRecoveryLinkMode,
                                  child: Text(
                                    s.t(
                                      'Cancel & Return to Sign In',
                                      'අවලංගු කර Sign In වෙත යන්න',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
