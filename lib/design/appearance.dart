import '../data/measurement.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fonts.dart';
import 'strings.dart';

/// Brand palettes. [seed] drives the color scheme, [accent] is the "gold
/// thread" used for highlights and the second stop of the brand gradient.
enum Palette {
  /// The default, matching the app design: deep purple frame, light
  /// lavender cards and a pink-to-orange action gradient.
  royal(
    'Quraishi Royal',
    Color(0xff5b2a86),
    Color(0xffff8a3d),
    gradientColors: [Color(0xffff4f6d), Color(0xffff8a3d)],
    tagColors: [Color(0xffe3409b), Color(0xffb847d6)],
    frameColors: [Color(0xff2b0d45), Color(0xff4b1a6c)],
  ),
  midnight('Midnight Luxury', Color(0xffe0287d), Color(0xffffb547)),
  violet('Royal Violet', Color(0xff7c4dff), Color(0xffffc857)),
  obsidian('Obsidian Orange', Color(0xffff6a1f), Color(0xffffd166)),
  arctic('Arctic Light', Color(0xff2f80ed), Color(0xff56ccf2)),
  pearl('Pearl Rose', Color(0xffd6457a), Color(0xfff6b8a8)),
  emerald('Emerald Professional', Color(0xff00a383), Color(0xffd4af37));

  const Palette(
    this.label,
    this.seed,
    this.accent, {
    this.gradientColors,
    this.tagColors,
    this.frameColors,
  });
  final String label;
  final Color seed;
  final Color accent;
  final List<Color>? gradientColors;
  final List<Color>? tagColors;

  /// A coloured page frame behind the cards (null: plain surface).
  final List<Color>? frameColors;

  List<Color> get gradient =>
      gradientColors ?? [seed, Color.lerp(seed, accent, 0.62)!];
}

abstract final class Design {
  static const gap = 8.0;
  static const inset = 20.0;
  static const tablet = 600.0;
  static const desktop = 900.0;
  static const maxContent = 1180.0;
  static const radius = BorderRadius.all(Radius.circular(16));
  static const radiusLarge = BorderRadius.all(Radius.circular(24));
  static const transition = Duration(milliseconds: 220);

  /// Deep plum-black taken from the Quraishi Tailor logo.
  static const night = Color(0xff120510);
}

/// Brand values that Material's [ColorScheme] has no slot for.
class BrandColors extends ThemeExtension<BrandColors> {
  const BrandColors({
    required this.gradient,
    required this.accent,
    required this.glow,
    required this.tag,
    required this.frame,
    required this.onFrame,
    required this.nav,
    required this.onNav,
  });
  final List<Color> gradient;
  final Color accent;
  final Color glow;

  /// Small badges such as "۳ لباس".
  final List<Color> tag;

  /// Page background behind the cards, and text/icons drawn on it.
  final List<Color> frame;
  final Color onFrame;

  /// Bottom navigation bar, and its inactive icons/labels.
  final Color nav;
  final Color onNav;

  LinearGradient get linear => LinearGradient(
    colors: gradient,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  LinearGradient get tagGradient => LinearGradient(colors: tag);

  @override
  BrandColors copyWith({List<Color>? gradient, Color? accent, Color? glow}) =>
      BrandColors(
        gradient: gradient ?? this.gradient,
        accent: accent ?? this.accent,
        glow: glow ?? this.glow,
        tag: tag,
        frame: frame,
        onFrame: onFrame,
        nav: nav,
        onNav: onNav,
      );

  @override
  BrandColors lerp(BrandColors? other, double t) {
    if (other == null) return this;
    List<Color> mix(List<Color> a, List<Color> b) => [
      for (var i = 0; i < a.length && i < b.length; i++)
        Color.lerp(a[i], b[i], t)!,
    ];
    return BrandColors(
      gradient: mix(gradient, other.gradient),
      accent: Color.lerp(accent, other.accent, t)!,
      glow: Color.lerp(glow, other.glow, t)!,
      tag: mix(tag, other.tag),
      frame: mix(frame, other.frame),
      onFrame: Color.lerp(onFrame, other.onFrame, t)!,
      nav: Color.lerp(nav, other.nav, t)!,
      onNav: Color.lerp(onNav, other.onNav, t)!,
    );
  }
}

class Appearance {
  const Appearance({
    this.palette = Palette.royal,
    this.mode = ThemeMode.light,
    this.language = AppLanguage.fa,
    this.unit = LengthUnit.cm,
  });
  final Palette palette;
  final ThemeMode mode;
  final AppLanguage language;
  final LengthUnit unit;

  /// Reads `palette:mode[:language]`; older values without a language
  /// keep working and default to Persian.
  static Appearance decode(String? saved) {
    final parts = (saved ?? '').split(':');
    if (parts.length < 2 || parts.length > 4) return const Appearance();
    final palette = Palette.values.asNameMap()[parts[0]];
    final mode = ThemeMode.values.asNameMap()[parts[1]];
    final language = parts.length >= 3
        ? AppLanguage.values.asNameMap()[parts[2]]
        : AppLanguage.fa;
    if (palette == null || mode == null || language == null) {
      return const Appearance();
    }
    return Appearance(
      palette: palette,
      mode: mode,
      unit: parts.length == 4 && parts[3] == "inch"
          ? LengthUnit.inch
          : LengthUnit.cm,
      language: language,
    );
  }

  String get encoded =>
      '${palette.name}:${mode.name}:${language.name}${unit == LengthUnit.inch ? ':inch' : ''}';

  Appearance copyWith({
    Palette? palette,
    ThemeMode? mode,
    AppLanguage? language,
    LengthUnit? unit,
  }) => Appearance(
    palette: palette ?? this.palette,
    mode: mode ?? this.mode,
    language: language ?? this.language,
    unit: unit ?? this.unit,
  );

  ThemeData theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    Color tint(double alpha) => Color.alphaBlend(
      palette.seed.withValues(alpha: alpha),
      dark ? const Color(0xff0b060b) : const Color(0xfffcfafc),
    );
    final scheme =
        ColorScheme.fromSeed(
          seedColor: palette.seed,
          brightness: brightness,
        ).copyWith(
          primary: palette.seed,
          onPrimary: Colors.white,
          secondary: palette.accent,
          onSecondary: const Color(0xff1c1200),
          surface: tint(dark ? 0.05 : 0.03),
          surfaceContainerLowest: tint(dark ? 0.03 : 0.0),
          surfaceContainerLow: tint(dark ? 0.07 : 0.025),
          surfaceContainer: tint(dark ? 0.10 : 0.045),
          surfaceContainerHigh: tint(dark ? 0.14 : 0.075),
          surfaceContainerHighest: tint(dark ? 0.18 : 0.11),
        );
    final outline = scheme.outlineVariant.withValues(alpha: dark ? 0.35 : 0.6);
    const shape = RoundedRectangleBorder(borderRadius: Design.radius);
    const buttonSize = Size(0, 52);
    const buttonText = TextStyle(fontWeight: FontWeight.w700, fontSize: 15);

    // The web build may run offline, so bundle a Persian-capable fallback.
    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: appFontFamily,
      fontFamilyFallback: kIsWeb ? const ['Amiri'] : null,
    );
    final text = base.textTheme;
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      visualDensity: VisualDensity.standard,
      extensions: [
        BrandColors(
          gradient: palette.gradient,
          accent: palette.accent,
          glow: palette.gradient.first.withValues(alpha: dark ? 0.45 : 0.3),
          tag: palette.tagColors ?? palette.gradient,
          frame: palette.frameColors ?? [scheme.surface, scheme.surface],
          onFrame: palette.frameColors == null
              ? scheme.onSurface
              : Colors.white,
          nav: palette.frameColors == null
              ? scheme.surfaceContainerHigh
              : Color.lerp(palette.frameColors!.first, Colors.black, 0.15)!,
          onNav: palette.frameColors == null
              ? scheme.onSurfaceVariant
              : Colors.white.withValues(alpha: 0.85),
        ),
      ],
      textTheme: text.copyWith(
        headlineLarge: text.headlineLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
        ),
        headlineMedium: text.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        headlineSmall: text.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: Design.radiusLarge,
          side: BorderSide(color: outline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? scheme.surfaceContainerHigh : Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        border: const OutlineInputBorder(
          borderRadius: Design.radius,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: Design.radius,
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: Design.radius,
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        prefixIconColor: scheme.onSurfaceVariant,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: shape,
          textStyle: buttonText,
          side: BorderSide(color: outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: shape, textStyle: buttonText),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: dark
              ? scheme.primary.withValues(alpha: 0.2)
              : scheme.primary,
          selectedForegroundColor: dark ? scheme.onSurface : Colors.white,
          side: BorderSide(color: outline),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: outline),
        backgroundColor: scheme.surfaceContainerHigh,
        selectedColor: scheme.primary.withValues(alpha: 0.22),
        checkmarkColor: scheme.primary,
        labelStyle: TextStyle(color: scheme.onSurface),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      ),
      listTileTheme: const ListTileThemeData(shape: shape),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        elevation: 0,
        backgroundColor: scheme.surfaceContainerHigh,
        indicatorColor: scheme.primary.withValues(alpha: 0.22),
        labelTextStyle: WidgetStatePropertyAll(
          text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: 0.22),
        selectedLabelTextStyle: text.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        shape: shape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(28)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHighest,
        shape: shape,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
      ),
      dividerTheme: DividerThemeData(color: outline, space: 1),
    );
  }
}

class AppearanceStore {
  static const _key = 'appearance.v2';

  /// Settings saved before the redesign. Only the language is carried over,
  /// so every device switches once to the new default look; any theme chosen
  /// after that is kept as usual.
  static const _legacyKey = 'appearance.v1';
  final _preferences = SharedPreferencesAsync();

  Future<Appearance> load() async {
    final saved = await _preferences.getString(_key);
    if (saved != null) return Appearance.decode(saved);
    final legacy = await _preferences.getString(_legacyKey);
    return Appearance(
      language: legacy == null
          ? AppLanguage.fa
          : Appearance.decode(legacy).language,
    );
  }

  Future<void> save(Appearance value) =>
      _preferences.setString(_key, value.encoded);
}
