import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'design/appearance.dart';
import 'design/fonts.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadAppFont();
  final store = AppearanceStore();
  Appearance initial;
  try {
    initial = await store.load();
  } on Exception {
    initial = const Appearance();
  }
  runApp(
    ProviderScope(
      overrides: [
        initialAppearance.overrideWithValue(initial),
        saveAppearance.overrideWithValue(store.save),
      ],
      child: const TailorApp(),
    ),
  );
}
