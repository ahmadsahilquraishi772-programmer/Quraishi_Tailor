import 'package:flutter/services.dart';

/// The app's Persian UI font.
const appFontFamily = 'BahijNazanin';

/// Registers every Bahij Nazanin file found in `assets/fonts/`, whatever its
/// exact file name (e.g. `BahijNazanin-Regular.ttf`, `Bahij_Nazanin-Bold.ttf`).
///
/// If none is present the app silently uses the platform font, so a missing
/// font file never breaks the build or the app.
Future<void> loadAppFont() async {
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final files = manifest.listAssets().where((path) {
      final name = path.toLowerCase().replaceAll(RegExp(r'[^a-z.]'), '');
      return path.startsWith('assets/fonts/') &&
          name.contains('bahij') &&
          name.contains('nazanin') &&
          (name.endsWith('.ttf') || name.endsWith('.otf'));
    }).toList();
    if (files.isEmpty) return;
    final loader = FontLoader(appFontFamily);
    for (final file in files) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  } catch (_) {
    // Fall back to the platform font.
  }
}
