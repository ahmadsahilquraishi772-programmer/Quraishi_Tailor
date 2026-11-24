import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show AssetImage;
import 'package:quraishi_tailor/app.dart';
import 'package:quraishi_tailor/design/strings.dart';

const _poster = AssetImage('assets/brand/launch.png');

void main() {
  testWidgets('Brand intro plays once, then reveals the gallery', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: TailorApp()));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.image(_poster), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.image(_poster), findsNothing);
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
    expect(find.image(_poster), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2301));
    await tester.pump();
    expect(find.image(_poster), findsNothing);
  });
}
