import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Palette {
  midnight('Midnight Luxury', Color(0xff642e80)),
  violet('Royal Violet', Color(0xff673ab7)),
  obsidian('Obsidian Orange', Color(0xffc34a12)),
  arctic('Arctic Light', Color(0xff316894)),
  pearl('Pearl Rose', Color(0xffa33a68)),
  emerald('Emerald Professional', Color(0xff006958));

  const Palette(this.label, this.seed);
  final String label;
  final Color seed;
}

abstract final class Design {
  static const gap = 8.0;
  static const inset = 20.0;
  static const tablet = 600.0;
  static const desktop = 900.0;
  static const radius = BorderRadius.all(Radius.circular(16));
  static const transition = Duration(milliseconds: 180);
}

class Appearance {
  const Appearance({
    this.palette = Palette.midnight,
    this.mode = ThemeMode.dark,
  });
  final Palette palette;
  final ThemeMode mode;

  static Appearance decode(String? saved) {
    for (final palette in Palette.values) {
      for (final mode in ThemeMode.values) {
        if (saved == '${palette.name}:${mode.name}') {
          return Appearance(palette: palette, mode: mode);
        }
      }
    }
    return const Appearance();
  }

  String get encoded => '${palette.name}:${mode.name}';

  ThemeData theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: palette.seed,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(borderRadius: Design.radius),
      ),
    );
  }
}

class AppearanceStore {
  static const _key = 'appearance.v1';
  final _preferences = SharedPreferencesAsync();
  Future<Appearance> load() async =>
      Appearance.decode(await _preferences.getString(_key));
  Future<void> save(Appearance value) =>
      _preferences.setString(_key, value.encoded);
}
