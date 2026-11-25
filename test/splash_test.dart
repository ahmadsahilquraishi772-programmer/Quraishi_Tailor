import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ValueKey;
import 'package:quraishi_tailor/app.dart';
import 'package:quraishi_tailor/design/strings.dart';

final _poster = find.byKey(const ValueKey('launch-logo'));

void main() {
  testWidgets('Brand intro plays once, then reveals the gallery', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: TailorApp()));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(_poster, findsOneWidget);
    await tester.pumpAndSettle();
    expect(_poster, findsNothing);
    expect(
      find.text(TailorSection.home.description(const Tr(AppLanguage.fa))),
      findsOneWidget,
    );
  });

  testWidgets('The launch artwork stays for three seconds after a tap', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: TailorApp()));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_poster, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2301));
    await tester.pump();
    expect(_poster, findsNothing);
  });
}
