import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_system/app.dart';

void main() {
  testWidgets('POS App loads smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: GroceryPosApp(),
      ),
    );

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}