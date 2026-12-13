import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/app/app.dart';
import 'package:lucidtracker/app/providers.dart';
import 'package:lucidtracker/data/db/app_database.dart';

void main() {
  testWidgets('app boots to the journal', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const DreamApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Journal'), findsWidgets);
    expect(find.text('Record'), findsOneWidget);
  });
}
