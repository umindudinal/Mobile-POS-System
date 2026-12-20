import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://ruqrwmcaynaghbdhdqaw.supabase.co',
    publishableKey: 'sb_publishable_Epyx2P4iZumHqutcDzBZew_6ymcUgUx',
  );

  runApp(
    const ProviderScope(
      child: GroceryPosApp(),
    ),
  );
}