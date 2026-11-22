import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quraishi_tailor/app.dart';
import 'package:quraishi_tailor/data/customer_provider.dart';
import 'package:quraishi_tailor/data/customer_store.dart';
import 'package:sqlite3/sqlite3.dart';

import 'session_fixture.dart';

void main() {
  testWidgets('Side navigation remains usable in a short window', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 220);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(overrides: [verifiedSession], child: const TailorApp()),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final settings = find.byIcon(Icons.settings_outlined);
    await tester.ensureVisible(settings);
    await tester.pumpAndSettle();
    await tester.tap(settings);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Workspace>(find.byType(Workspace)).section,
      TailorSection.settings,
    );
  });

  for (final width in [390.0, 1024.0]) {
    testWidgets('All workspace destinations at width $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            verifiedSession,
            customerStoreProvider.overrideWith((ref) async {
              final store = CustomerStore(sqlite3.openInMemory(), 'test-user');
              ref.onDispose(store.close);
              return store;
            }),
          ],
          child: const TailorApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(width < 600 ? NavigationBar : NavigationRail),
        findsOneWidget,
      );
      for (final section in [
        ...TailorSection.values.skip(1),
        TailorSection.home,
      ]) {
        await tester.tap(find.byIcon(section.icon));
        await tester.pumpAndSettle();
        expect(find.text(section.description), findsOneWidget);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(Workspace)),
        );
        expect(
          container
              .read(routerProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          section.path,
        );
      }
    });
  }
}
