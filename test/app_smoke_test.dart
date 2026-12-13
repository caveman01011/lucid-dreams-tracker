import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_app.dart';

void main() {
  testWidgets('app boots to the empty journal', (tester) async {
    final db = await pumpTestApp(tester);
    expect(find.text('Journal'), findsWidgets);
    expect(find.text('Record'), findsOneWidget);
    expect(find.text('Your first dream goes here'), findsOneWidget);
    await disposeTestApp(tester, db);
  });
}
