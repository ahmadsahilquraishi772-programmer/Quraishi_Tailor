import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'design/splash.dart';
import 'design/appearance.dart';
import 'design/fonts.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final app = _loadApp();
  runApp(
    Directionality(
      textDirection: TextDirection.rtl,
      child: SplashGate(
        waitForPoster: true,
        child: FutureBuilder<Widget>(
          future: app,
          builder: (_, state) =>
              state.data ?? const ColoredBox(color: Color(0xff19071d)),
        ),
      ),
    ),
  );
}

Future<Widget> _loadApp() async {
  final fonts = loadAppFont();
  final store = AppearanceStore();
  Appearance initial;
  try {
    initial = await store.load();
  } on Exception {
    initial = const Appearance();
  }
  await fonts;
  return ProviderScope(
    overrides: [
      initialAppearance.overrideWithValue(initial),
      saveAppearance.overrideWithValue(store.save),
    ],
    child: const TailorApp(showIntro: false),
  );
}
