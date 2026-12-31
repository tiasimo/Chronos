import 'package:chronos/main.dart';
import 'package:chronos/services/chronos_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  testWidgets('ChronosApp shows first-launch onboarding when fresh', (WidgetTester tester) async {
    await initializeDateFormatting('it_IT');
    final store = ChronosStore();
    await tester.pumpWidget(ChronosApp(store: store));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('BENVENUTO IN CHRONOS'), findsOneWidget);
  });
}
