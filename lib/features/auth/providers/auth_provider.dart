import 'dart:async';
import 'package:flutter/foundation.dart';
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

/// Set during app startup when launched via a password-reset redirect link.
final initialPasswordRecoveryProvider = Provider<bool>((ref) => false);

/// Tracks whether Supabase triggered a `passwordRecovery` session (e.g. when
/// the user opens a password-reset link in Chrome or via Android deep link).
class PasswordRecoveryNotifier extends StateNotifier<bool> {
  PasswordRecoveryNotifier([super.initial = false]);

  void markRecoveryPending() => state = true;
  void clear() => state = false;
}

final passwordRecoveryProvider =
    StateNotifierProvider<PasswordRecoveryNotifier, bool>((ref) {
  final initial = ref.watch(initialPasswordRecoveryProvider);
  return PasswordRecoveryNotifier(initial);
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
          ref.read(passwordRecoveryProvider.notifier).markRecoveryPending();
        } else if (authState.event == AuthChangeEvent.signedOut) {
          ref.read(passwordRecoveryProvider.notifier).clear();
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
  static const mobileRedirectUrl = 'io.supabase.grocerypos://reset-callback';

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

  /// Sends a password reset email with a platform-appropriate redirect URL
  /// (current origin on Web, deep-link URI on mobile).
  Future<void> sendPasswordReset(String email) async {
    final redirectTo = kIsWeb ? Uri.base.origin : mobileRedirectUrl;
    await _supabase.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: redirectTo,
    );
  }

  /// Verifies the recovery OTP code sent to [email], activating a temporary
  /// recovery session so [updatePassword] can be called right in the app.
  Future<void> verifyRecoveryCode({
    required String email,
    required String code,
  }) async {
    await _supabase.auth.verifyOTP(
      email: email.trim(),
      token: code.trim(),
      type: OtpType.recovery,
    );
  }

  /// Updates the currently authenticated (or recovery-verified) user's password.
  Future<void> updatePassword(String newPassword) async {
    await _supabase.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  static String friendlyError(Object error, {bool isSi = false}) {
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        return isSi
            ? 'Email හෝ Password වැරදියි. නැවත පරීක්ෂා කරන්න.'
            : 'Invalid email or password. Please check and try again.';
      }
      if (msg.contains('email not confirmed')) {
        return isSi
            ? 'ඔබේ Email එක තවම confirm කරලා නෑ. Inbox එක පරීක්ෂා කරන්න.'
            : 'Your email is not confirmed yet. Please check your inbox.';
      }
      if (msg.contains('user already registered')) {
        return isSi
            ? 'මේ Email එකෙන් account එකක් දැනටමත් තියෙනවා. Sign In වෙන්න.'
            : 'An account with this email already exists. Please sign in.';
      }
      if (msg.contains('password should be at least')) {
        return isSi
            ? 'Password එක අවම වශයෙන් අකුරු 6ක් විය යුතුයි.'
            : 'Password must be at least 6 characters long.';
      }
      if (msg.contains('token has expired') || msg.contains('invalid')) {
        return isSi
            ? 'Recovery code එක වැරදියි හෝ කල් ඉකුත් වී ඇත. නැවත code එකක් ගන්න.'
            : 'Invalid or expired recovery code. Please request a new one.';
      }
      if (msg.contains('rate limit') || msg.contains('too many requests')) {
        return isSi
            ? 'ඉතා ඉක්මනින් නැවත උත්සාහ කළා. ටික වේලාවකින් උත්සාහ කරන්න.'
            : 'Too many requests. Please wait a moment and try again.';
      }
      if (msg.contains('same_password') ||
          msg.contains('different from the old password')) {
        return isSi
            ? 'නව Password එක පරණ Password එකට වඩා වෙනස් විය යුතුයි.'
            : 'New password must be different from your current password.';
      }
      return error.message;
    }
    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('failed host lookup') ||
        text.contains('network')) {
      return isSi
          ? 'Internet සම්බන්ධතාවය පරීක්ෂා කරලා නැවත උත්සාහ කරන්න.'
          : 'Please check your internet connection and try again.';
    }
    return isSi ? 'දෝෂයක් ඇති වුණා: $error' : 'Something went wrong: $error';
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(ref.watch(supabaseClientProvider));
});
