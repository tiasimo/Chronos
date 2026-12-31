import 'package:chronos/main.dart';
import 'package:chronos/services/chronos_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('it_IT');
  });

  testWidgets('ChronosApp shows first-launch onboarding when fresh', (WidgetTester tester) async {
    final store = ChronosStore();
    await tester.pumpWidget(ChronosApp(store: store));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('BENVENUTO IN CHRONOS'), findsOneWidget);
  });

  testWidgets('ChronosShell renders full UI and profile avatar on tablet', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = ChronosStore()
      ..userName = 'Mattia'
      ..onboardingCompleted = true;

    await tester.pumpWidget(ChronosApp(store: store));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify Oggi renders with full height (not collapsed to 0!)
    expect(find.text('Ciao Mattia'), findsOneWidget);
    expect(find.text('M'), findsOneWidget); // Top-right Profile icon

    // Switch to Agenda and verify calendar renders
    await tester.tap(find.text('Agenda'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('LUN'), findsOneWidget);

    // Switch to Palestra
    await tester.tap(find.text('Palestra'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Palestra & Schede'), findsOneWidget);

    // Switch to Finanze
    await tester.tap(find.text('Finanze'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Finanze & Tesoro'), findsOneWidget);
  });
}
