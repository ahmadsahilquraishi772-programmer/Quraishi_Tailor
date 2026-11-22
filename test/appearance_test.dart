import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quraishi_tailor/app.dart';
import 'package:quraishi_tailor/design/appearance.dart';

import 'session_fixture.dart';

void main() {
  test(
    'Every palette and mode can be restored; invalid data uses defaults',
    () {
      for (final palette in Palette.values) {
        for (final mode in ThemeMode.values) {
          final saved = Appearance(palette: palette, mode: mode);
          final restored = Appearance.decode(saved.encoded);
          expect(restored.palette, palette);
          expect(restored.mode, mode);
        }
      }
      expect(Appearance.decode('invalid').encoded, const Appearance().encoded);
    },
  );

  testWidgets('Settings applies and saves a selected palette', (tester) async {
    Appearance? saved;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          verifiedSession,
          saveAppearance.overrideWithValue((value) async {
            saved = value;
          }),
        ],
        child: const TailorApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Midnight Luxury'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Emerald Professional').last);
    await tester.pumpAndSettle();
    expect(saved?.palette, Palette.emerald);
    expect(
      tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .darkTheme
          ?.colorScheme
          .primary,
      saved!.theme(Brightness.dark).colorScheme.primary,
    );
  });
}
