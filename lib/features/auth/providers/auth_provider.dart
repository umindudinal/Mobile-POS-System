import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  static String friendlyError(Object error) {
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        return 'Email හෝ Password වැරදියි. නැවත පරීක්ෂා කරන්න.';
      }
      if (msg.contains('email not confirmed')) {
        return 'ඔබේ Email එක තවම confirm කරලා නෑ. Inbox එක පරීක්ෂා කරන්න.';
      }
      if (msg.contains('user already registered')) {
        return 'මේ Email එකෙන් account එකක් දැනටමත් තියෙනවා. Sign In වෙන්න.';
      }
      if (msg.contains('password should be at least')) {
        return 'Password එක අවම වශයෙන් අකුරු 6ක් විය යුතුයි.';
      }
      return error.message;
    }
    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('failed host lookup') ||
        text.contains('network')) {
      return 'Internet සම්බන්ධතාවය පරීක්ෂා කරලා නැවත උත්සාහ කරන්න.';
    }
    return 'Login වීමේ දෝෂයක්: $error';
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(ref.watch(supabaseClientProvider));
});
