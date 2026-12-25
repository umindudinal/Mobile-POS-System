import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';
import 'features/auth/providers/auth_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final initialRecoveryFromUrl = kIsWeb &&
      (Uri.base.fragment.contains('type=recovery') ||
          Uri.base.queryParameters['type'] == 'recovery');

  await Supabase.initialize(
    url: 'https://ruqrwmcaynaghbdhdqaw.supabase.co',
    publishableKey: 'sb_publishable_Epyx2P4iZumHqutcDzBZew_6ymcUgUx',
  );

  bool earlyRecoveryEvent = initialRecoveryFromUrl;
  final earlySub =
      Supabase.instance.client.auth.onAuthStateChange.listen((authState) {
    if (authState.event == AuthChangeEvent.passwordRecovery) {
      earlyRecoveryEvent = true;
    }
  });

  // Give Supabase auth one microtask tick to flush any buffered recovery event
  await Future<void>.delayed(Duration.zero);
  await earlySub.cancel();

  runApp(
    ProviderScope(
      overrides: [
        initialPasswordRecoveryProvider.overrideWithValue(earlyRecoveryEvent),
      ],
      child: const GroceryPosApp(),
    ),
  );
}
