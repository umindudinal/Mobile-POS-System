import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/network/supabase_client.dart';

class AuthUserInfo {
  final String id;
  final String email;

  const AuthUserInfo({
    required this.id,
    required this.email,
  });

  factory AuthUserInfo.fromSupabaseUser(User user) {
    return AuthUserInfo(
      id: user.id,
      email: user.email ?? '',
    );
  }
}

class PasswordRecoveryNotifier extends StateNotifier<bool> {
  PasswordRecoveryNotifier() : super(false);

  void startRecovery() => state = true;
  void clearRecovery() => state = false;
}

/// True when the app is handling a Supabase password recovery link session
/// (`AuthChangeEvent.passwordRecovery`) or an in-flight OTP password reset.
final passwordRecoveryProvider =
    StateNotifierProvider<PasswordRecoveryNotifier, bool>((ref) {
  return PasswordRecoveryNotifier();
});

final authStateStreamProvider = StreamProvider<AuthUserInfo?>((ref) {
  final supabase = ref.watch(supabaseClientProvider);

  late final StreamController<AuthUserInfo?> controller;
  StreamSubscription<AuthState>? sub;

  controller = StreamController<AuthUserInfo?>(
    onListen: () {
      final initialUser = supabase.auth.currentUser;
      controller.add(
        initialUser != null
            ? AuthUserInfo.fromSupabaseUser(initialUser)
            : null,
      );

      sub = supabase.auth.onAuthStateChange.listen((authState) {
        if (authState.event == AuthChangeEvent.passwordRecovery) {
          ref.read(passwordRecoveryProvider.notifier).startRecovery();
        } else if (authState.event == AuthChangeEvent.signedOut) {
          ref.read(passwordRecoveryProvider.notifier).clearRecovery();
        }

        final user = authState.session?.user;
        controller.add(
          user != null ? AuthUserInfo.fromSupabaseUser(user) : null,
        );
      });
    },
    onCancel: () async {
      await sub?.cancel();
    },
  );

  ref.onDispose(() {
    sub?.cancel();
    controller.close();
  });

  return controller.stream;
});

/// Synchronously exposes the current authenticated user (null if signed out).
/// Overridable in widget tests.
final currentAuthUserProvider = Provider<AuthUserInfo?>((ref) {
  final asyncUser = ref.watch(authStateStreamProvider);
  return asyncUser.maybeWhen(
    data: (user) => user,
    orElse: () {
      try {
        final user = ref.read(supabaseClientProvider).auth.currentUser;
        return user != null ? AuthUserInfo.fromSupabaseUser(user) : null;
      } catch (_) {
        return null;
      }
    },
  );
});

class AuthService {
  final SupabaseClient _supabase;

  AuthService(this._supabase);

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Returns true if a session is immediately active, false if email confirmation is required.
  Future<bool> signUp({
    required String email,
    required String password,
  }) async {
    final res = await _supabase.auth.signUp(
      email: email.trim(),
      password: password,
    );
    return res.session != null;
  }

  Future<void> sendPasswordReset(String email) async {
    await _supabase.auth.resetPasswordForEmail(email.trim());
  }

  /// Verifies the 6-digit email recovery OTP sent via Supabase (Custom Gmail
  /// SMTP) and immediately updates the account password.
  Future<void> verifyRecoveryOtpAndResetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    await _supabase.auth.verifyOTP(
      email: email.trim(),
      token: otp.trim(),
      type: OtpType.recovery,
    );
    await _supabase.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  /// Updates the current signed-in recovery session's password (used when
  /// arriving via an email password recovery link).
  Future<void> updatePassword(String newPassword) async {
    await _supabase.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  static String friendlyError(Object error, {bool isSi = false}) {
    String t(String en, String si) => isSi ? si : en;

    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        return t(
          'Incorrect email or password. Please try again.',
          'Email හෝ Password වැරදියි. නැවත පරීක්ෂා කරන්න.',
        );
      }
      if (msg.contains('email not confirmed')) {
        return t(
          'Your email is not confirmed yet. Please check your inbox.',
          'ඔබේ Email එක තවම confirm කරලා නෑ. Inbox එක පරීක්ෂා කරන්න.',
        );
      }
      if (msg.contains('user already registered')) {
        return t(
          'An account with this email already exists. Please Sign In.',
          'මේ Email එකෙන් account එකක් දැනටමත් තියෙනවා. Sign In වෙන්න.',
        );
      }
      if (msg.contains('password should be at least')) {
        return t(
          'Password must be at least 6 characters.',
          'Password එක අවම වශයෙන් අකුරු 6ක් විය යුතුයි.',
        );
      }
      if (msg.contains('different from the old password') ||
          msg.contains('same_password')) {
        return t(
          'New password must be different from your current password.',
          'අලුත් Password එක පරණ Password එකට වඩා වෙනස් විය යුතුයි.',
        );
      }
      if (msg.contains('token has expired') ||
          msg.contains('otp_expired') ||
          msg.contains('invalid otp') ||
          msg.contains('token is invalid')) {
        return t(
          'Invalid or expired reset code. Please request a new code.',
          'Reset code එක වැරදියි හෝ කල් ඉකුත් වී ඇත. අලුත් code එකක් ගන්න.',
        );
      }
      if (msg.contains('rate limit') || msg.contains('too many requests')) {
        return t(
          'Too many attempts. Please wait a minute and try again.',
          'උත්සාහයන් වැඩියි. මිනිත්තුවක් ඉඳලා නැවත උත්සාහ කරන්න.',
        );
      }
      return error.message;
    }
    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('failed host lookup') ||
        text.contains('network')) {
      return t(
        'Please check your internet connection and try again.',
        'Internet සම්බන්ධතාවය පරීක්ෂා කරලා නැවත උත්සාහ කරන්න.',
      );
    }
    return t('Authentication error: $error', 'දෝෂයක් ඇතිවුණා: $error');
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(ref.watch(supabaseClientProvider));
});
