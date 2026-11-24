import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quraishi_tailor/app.dart';
import 'package:quraishi_tailor/data/customer_provider.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:quraishi_tailor/design/strings.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  testWidgets('Register, search and edit a customer through the workspace', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final store = CustomerStore(sqlite3.openInMemory(), 'test-user');
    addTearDown(store.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [customerStoreProvider.overrideWith((ref) async => store)],
        child: const TailorApp(),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder target) async {
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(tester.element(target), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.byIcon(Icons.people_outline));
    const tr = Tr(AppLanguage.fa);
    final nameField = find.byKey(const Key('customer-name'));
    final phoneField = find.byKey(const Key('customer-phone'));
    final saveButton = find.text('ذخیره و ادامه');
    expect(find.text(tr.newCustomer), findsNothing);
    await tap(find.byIcon(Icons.straighten));
    expect(find.textContaining('Q-01'), findsOneWidget);
    expect(find.text(tr.newCustomer), findsOneWidget);
    await tap(saveButton);
    expect(store.search(), isEmpty);
    await tester.enterText(nameField, 'Test Customer');
    await tester.enterText(phoneField, '12345');
    await tap(saveButton);
    await tester.enterText(find.byType(TextField).first, '105');
    await tap(find.text('پاکستانی'));
    await tap(find.text(tr.saveMeasurements));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(find.byIcon(Icons.people_outline));
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pumpAndSettle();
    expect(find.text('Test Customer'), findsNothing);
    await tester.enterText(find.byType(TextField), '234');
    await tester.pumpAndSettle();
    await tap(find.text('Test Customer'));
    // The customer details page opens; edit from its action row.
    expect(find.text(tr.customerDetails), findsOneWidget);
    await tap(find.text(tr.edit));
    await tester.enterText(nameField, 'Updated Customer');
    await tap(saveButton);
    await tap(find.text(tr.saveMeasurements));
    // Back on the refreshed details page.
    expect(find.text(tr.customerDetails), findsOneWidget);
    expect(find.text('Updated Customer'), findsOneWidget);
    expect(store.search().single.revision, 2);
    final customer = store.search().single;
    final order = store.orders(customer.id).single;
    expect(order.measurements!.values.first, 105);
    expect(order.details.collar?.name, 'pakistani');
    expect(store.pendingCount, 2);
  });
}
