import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'design/appearance.dart';
import 'design/components.dart';
import 'auth/account_gate.dart';
import 'auth/session.dart';
import 'customers/customer_panel.dart';
import 'gallery/design_gallery.dart';

final initialAppearance = Provider((ref) => const Appearance());
final saveAppearance = Provider<Future<void> Function(Appearance)>(
  (ref) => AppearanceStore().save,
);
final appearanceProvider = NotifierProvider<AppearanceController, Appearance>(
  AppearanceController.new,
);

class AppearanceController extends Notifier<Appearance> {
  @override
  Appearance build() => ref.watch(initialAppearance);

  Future<void> change(Appearance next) async {
    await ref.read(saveAppearance)(next);
    state = next;
  }
}

enum TailorSection {
  home('/', 'Home', Icons.home_outlined, 'Your tailoring workspace'),
  measurements(
    '/measurements',
    'Register Measurements',
    Icons.straighten,
    'Customer measurement records',
  ),
  customers(
    '/customers',
    'Customer Management',
    Icons.people_outline,
    'Customer profiles and order history',
  ),
  settings(
    '/settings',
    'Settings',
    Icons.settings_outlined,
    'Workspace preferences',
  );

  const TailorSection(this.path, this.label, this.icon, this.description);
  final String path;
  final String label;
  final IconData icon;
  final String description;
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      for (final section in TailorSection.values)
        GoRoute(
          path: section.path,
          builder: (_, _) => Workspace(section: section),
        ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class TailorApp extends ConsumerWidget {
  const TailorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'Quraishi Tailor',
    builder: (context, child) => AccountGate(child: child!),
    theme: ref.watch(appearanceProvider).theme(Brightness.light),
    darkTheme: ref.watch(appearanceProvider).theme(Brightness.dark),
    themeMode: ref.watch(appearanceProvider).mode,
    themeAnimationDuration: MediaQuery.maybeDisableAnimationsOf(context) == true
        ? Duration.zero
        : Design.transition,
    routerConfig: ref.watch(routerProvider),
  );
}

class Workspace extends StatelessWidget {
  const Workspace({required this.section, super.key});
  final TailorSection section;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Design.tablet;
    const sections = TailorSection.values;
    void select(int index) => context.go(sections[index].path);
    return Scaffold(
      appBar: AppBar(title: const Text('Quraishi Tailor')),
      body: SafeArea(
        child: Row(
          children: [
            if (wide)
              NavigationRail(
                scrollable: true,
                selectedIndex: section.index,
                onDestinationSelected: select,
                extended: MediaQuery.sizeOf(context).width >= Design.desktop,
                destinations: [
                  for (final item in sections)
                    NavigationRailDestination(
                      icon: Icon(item.icon),
                      label: Text(item.label),
                    ),
                ],
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(Design.inset),
                child: ListView(
                  children: [
                    Text(
                      section.label,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: Design.gap),
                    SectionPanel(child: Text(section.description)),
                    const SizedBox(height: Design.inset),
                    if (section == TailorSection.settings)
                      const AppearancePanel(),
                    if (section == TailorSection.customers)
                      const CustomerPanel(),
                    if (section == TailorSection.measurements)
                      const CustomerPanel(pickMeasurements: true),
                    if (section == TailorSection.settings)
                      const _SignOutButton(),
                    if (section == TailorSection.home)
                      for (final item in [
                        TailorSection.measurements,
                        TailorSection.customers,
                      ])
                        ListTile(
                          title: Text(item.label),
                          subtitle: Text(item.description),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => select(item.index),
                        ),
                    if (section == TailorSection.home) const DesignGallery(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: section.index,
              onDestinationSelected: select,
              labelBehavior:
                  NavigationDestinationLabelBehavior.onlyShowSelected,
              destinations: [
                for (final item in sections)
                  NavigationDestination(
                    icon: Icon(item.icon),
                    label: item.label,
                  ),
              ],
            ),
    );
  }
}

class _SignOutButton extends ConsumerWidget {
  const _SignOutButton();
  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton(
    onPressed: () async {
      try {
        final auth = await ref.read(backendProvider.future);
        await auth.signOut();
      } on Exception {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Sign out failed. Please retry.')),
          );
        }
      }
    },
    child: const Text('Sign out'),
  );
}

class AppearancePanel extends ConsumerStatefulWidget {
  const AppearancePanel({super.key});
  @override
  ConsumerState<AppearancePanel> createState() => _AppearancePanelState();
}

class _AppearancePanelState extends ConsumerState<AppearancePanel> {
  bool saving = false;

  Future<void> change(Appearance next) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await ref.read(appearanceProvider.notifier).change(next);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save appearance. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(appearanceProvider);
    return SectionPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Appearance', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: Design.inset),
          ChoiceField<Palette>(
            label: 'Color palette',
            value: current.palette,
            options: Palette.values,
            name: (item) => item.label,
            onChanged: saving
                ? null
                : (Palette palette) =>
                      change(Appearance(palette: palette, mode: current.mode)),
          ),
          const SizedBox(height: Design.inset),
          ChoiceField<ThemeMode>(
            label: 'Display mode',
            value: current.mode,
            options: ThemeMode.values,
            name: (item) => item.name,
            onChanged: saving
                ? null
                : (ThemeMode mode) =>
                      change(Appearance(palette: current.palette, mode: mode)),
          ),
        ],
      ),
    );
  }
}
