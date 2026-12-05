import 'package:contextos/core/constants/app_constants.dart';
import 'package:contextos/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ContextOsApp renders MaterialApp shell', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ContextOsApp()));
    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);
    // Advance splash bootstrap timers cleanly before disposal.
    await tester.pump(const Duration(seconds: 2));
  });
}
