import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quraishi_tailor/app.dart';
import 'package:quraishi_tailor/design/appearance.dart';
import 'package:quraishi_tailor/design/strings.dart';

void main() {
  test(
    'Every palette and mode can be restored; invalid data uses defaults',
    () {
      for (final palette in Palette.values) {
        for (final mode in ThemeMode.values) {
          for (final language in AppLanguage.values) {
            final saved = Appearance(
              palette: palette,
              mode: mode,
              language: language,
            );
            final restored = Appearance.decode(saved.encoded);
            expect(restored.palette, palette);
            expect(restored.mode, mode);
            expect(restored.language, language);
          }
        }
      }
      expect(Appearance.decode('invalid').encoded, const Appearance().encoded);
      // Settings saved before the language option still load (as Persian).
      final legacy = Appearance.decode('emerald:light');
      expect(legacy.palette, Palette.emerald);
      expect(legacy.language, AppLanguage.fa);
    },
  );

  testWidgets('Settings applies and saves a selected palette', (tester) async {
    Appearance? saved;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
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
    const tr = Tr(AppLanguage.fa);
    Future<void> choose(Palette palette) async {
      final swatch = find.text(tr.paletteName(palette)).last;
      await tester.ensureVisible(swatch);
      await tester.pumpAndSettle();
      await tester.tap(swatch);
      await tester.pumpAndSettle();
    }

    await choose(Palette.midnight);
    expect(saved?.palette, Palette.midnight);
    await choose(Palette.emerald);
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
