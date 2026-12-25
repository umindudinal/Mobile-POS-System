import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../providers/auth_provider.dart';

/// Shown automatically when the user opens a Supabase password recovery link,
/// or opened directly from Settings -> Security & Privacy ("Change Password").
class ResetPasswordScreen extends ConsumerStatefulWidget {
  final bool isFromSettings;

  const ResetPasswordScreen({
    super.key,
    this.isFromSettings = false,
  });

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  bool _obscure = true;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    final s = ref.read(appStringsProvider);

    setState(() {
      _isSaving = true;
      _errorMessage = null;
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
      if (widget.isFromSettings) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = AuthService.friendlyError(e, isSi: s.isSi);
        });
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final user = ref.watch(currentAuthUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isFromSettings
              ? s.t('Change Account Password', 'Account Password වෙනස් කරන්න')
              : s.t('Set New Password', 'නව Password එකක් සාදන්න'),
        ),
        automaticallyImplyLeading: widget.isFromSettings,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: AppTheme.primaryLight,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: const Icon(
                              Icons.lock_reset_rounded,
                              size: 32,
                              color: AppTheme.primaryGreen,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          widget.isFromSettings
                              ? s.t(
                                  'Update Account Password',
                                  'Account Password යාවත්කාලීන කරන්න',
                                )
                              : s.t(
                                  'Create Your New Password',
                                  'ඔබේ නව Password එක සාදන්න',
                                ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        if (user != null && user.email.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            user.email,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primaryGreen,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        if (_errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.dangerBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.dangerFg,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        TextFormField(
                          controller: _newPassCtrl,
                          obscureText: _obscure,
                          autofocus: true,
                          decoration: InputDecoration(
                            labelText: s.t('New Password', 'නව Password'),
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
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
                          obscureText: _obscure,
                          decoration: InputDecoration(
                            labelText: s.t(
                              'Confirm New Password',
                              'නව Password නැවත ඇතුළත් කරන්න',
                            ),
                            prefixIcon: const Icon(Icons.lock_reset_outlined),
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
                          onFieldSubmitted: (_) => _submit(),
                        ),
                        const SizedBox(height: 20),
                        PrimaryButton(
                          label: s.t('Update Password', 'Password Update කරන්න'),
                          icon: Icons.check_circle_outline_rounded,
                          isLoading: _isSaving,
                          onPressed: _submit,
                        ),
                        if (!widget.isFromSettings) ...[
                          const SizedBox(height: 10),
                          TextButton(
                            onPressed: _isSaving
                                ? null
                                : () {
                                    ref
                                        .read(passwordRecoveryProvider.notifier)
                                        .clear();
                                  },
                            child: Text(s.cancel),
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
      ),
    );
  }
}
