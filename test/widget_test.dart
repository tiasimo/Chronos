import 'package:chronos/main.dart';
import 'package:chronos/models/chronos_models.dart';
import 'package:chronos/services/chronos_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('it_IT');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  ChronosStore createReadyStore() {
    final store = ChronosStore()
      ..loaded = true
      ..onboardingCompleted = true
      ..userName = 'Mattia'
      ..subWidgets['livingParticles'] = false; // Evita ticker infinito in pumpAndSettle

    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final yIso = ChronosStore.isoOf(yesterday);
    store.items.addAll([
      ChronosItem(
        id: 't_overdue',
        kind: ItemKind.task,
        title: 'Scheda Marco Rossi',
        subtitle: '4 gg/sett · PPL',
        dateIso: yIso,
        sourceModule: 'work',
        colorHex: 0xFF3CDDC7,
      ),
      ChronosItem(
        id: 'e_past_shift',
        kind: ItemKind.event,
        title: 'Turno Palestra Ieri',
        dateIso: yIso,
        sourceModule: 'work',
        colorHex: 0xFF7C83FF,
      ),
    ]);
    return store;
  }

  testWidgets('Fresh launch opens clean 4-step Onboarding', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = ChronosStore()..loaded = true;
    await tester.pumpWidget(ChronosApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('Benvenuto in Chronos'), findsOneWidget);
    expect(find.text('Step 1 di 4'), findsOneWidget);
  });

  testWidgets('Tablet (1280x800): ChronosShell renders non-zero, Profile avatar visible, Overdue filters Task vs Event, all tabs render cleanly', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = createReadyStore();
    await tester.pumpWidget(ChronosApp(store: store));
    await tester.pumpAndSettle();

    // Verifica anti-collapse Stack (regressione v1.0.4)
    final shellSize = tester.getSize(find.byType(ChronosShell));
    expect(shellSize.height, greaterThan(600));

    // Avatar Profilo visibile in alto a destra
    expect(find.byKey(const Key('chronos_profile_avatar')), findsOneWidget);

    // Home mostra "In arretrato" SOLO per la Task scaduta, MAI per l'Evento passato!
    expect(find.text('In arretrato'), findsOneWidget);
    expect(find.text('Scheda Marco Rossi'), findsOneWidget);
    expect(find.text('Turno Palestra Ieri'), findsNothing);

    // Naviga in Agenda e verifica calendario mensile completo sempre visibile
    await tester.tap(find.text('Agenda').first);
    await tester.pumpAndSettle();
    expect(find.text('LUN'), findsOneWidget);

    // Naviga sugli altri moduli principali senza errori di layout
    for (final tab in const ['Palestra', 'Studio', 'Lavoro', 'Salute', 'Atlas', 'Finanze']) {
      await tester.tap(find.text(tab).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // Apri Profilo dall'avatar fluttuante
    await tester.tap(find.byKey(const Key('chronos_profile_avatar')));
    await tester.pumpAndSettle();
    expect(find.text('Connessioni & Sync'), findsOneWidget);
  });

  testWidgets('Mobile (390x844): ChronosShell renders bottom dock, Profile avatar, Overdue & Agenda cleanly', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = createReadyStore();
    await tester.pumpWidget(ChronosApp(store: store));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('chronos_profile_avatar')), findsOneWidget);
    expect(find.text('In arretrato'), findsOneWidget);
    expect(find.text('Scheda Marco Rossi'), findsOneWidget);
    expect(find.text('Turno Palestra Ieri'), findsNothing);

    await tester.tap(find.text('Agenda').first);
    await tester.pumpAndSettle();
    expect(find.text('LUN'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Verifica tutti gli altri moduli + Profilo su Mobile 390x844 (zero RenderFlex overflow!)
    for (final tab in const ['Palestra', 'Studio', 'Lavoro', 'Salute', 'Atlas', 'Finanze']) {
      final finder = find.text(tab).first;
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byKey(const Key('chronos_profile_avatar')));
    await tester.pumpAndSettle();
    expect(find.text('Connessioni & Sync'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
