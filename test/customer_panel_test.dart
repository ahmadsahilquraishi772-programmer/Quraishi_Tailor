import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quraishi_tailor/app.dart';
import 'package:quraishi_tailor/data/customer_provider.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:sqlite3/sqlite3.dart';

import 'session_fixture.dart';

void main() {
  testWidgets('Register, search and edit a customer through the workspace', (
    tester,
  ) async {
    final store = CustomerStore(sqlite3.openInMemory(), 'test-user');
    addTearDown(store.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          verifiedSession,
          customerStoreProvider.overrideWith((ref) async => store),
        ],
        child: const TailorApp(),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.byIcon(Icons.people_outline));
    await tap(find.text('Add customer'));
    await tap(find.text('Save customer'));
    expect(store.search(), isEmpty);
    await tester.enterText(find.byType(TextField).first, 'Test Customer');
    await tester.enterText(find.byType(TextField).last, '12345');
    await tap(find.text('Save customer'));
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pumpAndSettle();
    expect(find.text('Test Customer'), findsNothing);
    await tester.enterText(find.byType(TextField), '234');
    await tester.pumpAndSettle();
    await tap(find.text('Test Customer'));
    await tester.enterText(find.byType(TextField).first, 'Updated Customer');
    await tap(find.text('Save customer'));
    expect(find.text('Updated Customer'), findsOneWidget);
    expect(store.search().single.revision, 2);
    expect(store.pendingCount, 1);
  });
}
