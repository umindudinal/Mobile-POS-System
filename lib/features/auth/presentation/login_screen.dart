import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../providers/auth_provider.dart';
import '../providers/shop_switch_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  final _shopNameCtrl = TextEditingController();

  bool _isSignUp = false;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _shopNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      if (_isSignUp) {
        final shopName = _shopNameCtrl.text.trim();
        final signedInImmediately = await authService.signUp(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );

        if (shopName.isNotEmpty) {
          // Store the typed shop name until ShopSwitchGate confirms this
          // account, avoiding overwriting a previous shop's local settings
          // before account switch confirmation.
          await ShopSwitchNotifier.savePendingSignupShopName(shopName);
        }

        if (mounted && !signedInImmediately) {
          final s = ref.read(appStringsProvider);
          setState(() {
            _isSignUp = false;
            _infoMessage = s.t(
              'Account created! Please open the confirmation link in your email inbox and sign in.',
              'Account එක හැදුණා! ඔබේ Email inbox එකේ තියෙන confirmation link එක click කරලා Sign In වෙන්න.',
            );
          });
        }
      } else {
        await authService.signIn(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = AuthService.friendlyError(e);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final s = ref.read(appStringsProvider);
    final resetEmailCtrl = TextEditingController(text: _emailCtrl.text.trim());
    final submitted = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          s.t('Reset Password', 'Password Reset කරන්න'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.t(
                  'Enter your email address. We will send you a password reset link.',
                  'ඔබේ Email ලිපිනය ඇතුළත් කරන්න. Password reset link එකක් එවනු ඇත.',
                ),
                style:
                    const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: resetEmailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: s.t('Email', 'Email ලිපිනය'),
                  prefixIcon: const Icon(Icons.email_outlined),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.t('Send Link', 'Link එක යවන්න')),
          ),
        ],
      ),
    );

    final email = resetEmailCtrl.text.trim();
    resetEmailCtrl.dispose();

    if (submitted == true && email.isNotEmpty) {
      try {
        await ref.read(authServiceProvider).sendPasswordReset(email);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTheme.primaryGreen,
              content: Text(
                s.t(
                  'Password reset email sent. Please check your inbox.',
                  'Password reset email එක යැව්වා. Inbox බලන්න.',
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
              content: Text(AuthService.friendlyError(e)),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final language = ref.watch(appLanguageProvider);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: SegmentedButton<AppLanguage>(
                      segments: const [
                        ButtonSegment(
                          value: AppLanguage.en,
                          label: Text('English'),
                        ),
                        ButtonSegment(
                          value: AppLanguage.si,
                          label: Text('සිංහල'),
                        ),
                      ],
                      selected: {language},
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        textStyle: WidgetStateProperty.all(
                          const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      onSelectionChanged: (sel) {
                        ref
                            .read(appLanguageProvider.notifier)
                            .setLanguage(sel.first);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Brand Hero Header
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.primaryDark, AppTheme.primaryGreen],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primaryGreen.withValues(alpha: 0.25),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(
                            Icons.storefront_rounded,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Grocery POS',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          s.t(
                            'Offline-first POS system with secure Cloud Sync',
                            'ආරක්ෂිත Cloud Sync සමඟ ඔබේ කඩේ POS පද්ධතිය',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Form Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SegmentedButton<bool>(
                              segments: [
                                ButtonSegment(
                                  value: false,
                                  label: Text(s.t('Sign In', 'Sign In')),
                                  icon: const Icon(Icons.login_rounded, size: 18),
                                ),
                                ButtonSegment(
                                  value: true,
                                  label: Text(s.t('Register', 'ලියාපදිංචිය')),
                                  icon: const Icon(Icons.person_add_outlined,
                                      size: 18),
                                ),
                              ],
                              selected: {_isSignUp},
                              onSelectionChanged: (sel) {
                                setState(() {
                                  _isSignUp = sel.first;
                                  _errorMessage = null;
                                  _infoMessage = null;
                                });
                              },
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

                            if (_isSignUp) ...[
                              TextFormField(
                                controller: _shopNameCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: InputDecoration(
                                  labelText: s.t(
                                    'Shop Name (Optional)',
                                    'කඩේ නම (විකල්පයි)',
                                  ),
                                  hintText: 'e.g., Perera Super Grocery',
                                  prefixIcon: const Icon(Icons.store_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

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

                            const SizedBox(height: 12),

                            TextFormField(
                              controller: _passwordCtrl,
                              obscureText: _obscurePassword,
                              autofillHints: _isSignUp
                                  ? const [AutofillHints.newPassword]
                                  : const [AutofillHints.password],
                              decoration: InputDecoration(
                                labelText: s.t('Password', 'මුරපදය (Password)'),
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

                            if (_isSignUp) ...[
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _confirmPasswordCtrl,
                                obscureText: _obscurePassword,
                                decoration: InputDecoration(
                                  labelText: s.t(
                                    'Confirm Password',
                                    'Password නැවත ඇතුළත් කරන්න',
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
                            ],

                            if (!_isSignUp) ...[
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : _showForgotPasswordDialog,
                                  child: Text(
                                    s.t('Forgot Password?', 'Password අමතකද?'),
                                  ),
                                ),
                              ),
                            ] else
                              const SizedBox(height: 18),

                            PrimaryButton(
                              label: _isSignUp
                                  ? s.t('Create Shop Account', 'කඩේ ගිණුම සාදන්න')
                                  : s.t('Sign In to POS', 'POS වෙත පිවිසෙන්න'),
                              icon: _isSignUp
                                  ? Icons.person_add_rounded
                                  : Icons.login_rounded,
                              isLoading: _isSubmitting,
                              onPressed: _submit,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Offline-first reassurance pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_user_outlined,
                          size: 18,
                          color: AppTheme.primaryGreen,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            s.t(
                              'Once signed in, you can keep billing even without internet (Offline).',
                              'එක පාරක් login වුණාට පස්සේ internet නැතුවත් (Offline) බිල් දාන්න පුළුවන්.',
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primaryDark,
                            ),
                          ),
                        ),
                      ],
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
