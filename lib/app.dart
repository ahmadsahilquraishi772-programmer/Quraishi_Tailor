import 'data/measurement.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'backup/backup_panel.dart';
import 'customers/customer_panel.dart';
import 'design/appearance.dart';
import 'design/components.dart';
import 'design/splash.dart';
import 'design/strings.dart';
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
  home('/', Icons.home_outlined, Icons.home_rounded),
  measurements('/measurements', Icons.straighten, Icons.straighten_rounded),
  customers('/customers', Icons.people_outline, Icons.people_rounded),
  settings('/settings', Icons.settings_outlined, Icons.settings_rounded);

  const TailorSection(this.path, this.icon, this.activeIcon);
  final String path;
  final IconData icon;
  final IconData activeIcon;

  /// Short name for navigation bars.
  String label(Tr tr) => switch (this) {
    home => tr.isFa ? 'خانه' : 'Home',
    measurements => tr.isFa ? 'ثبت اندازه' : 'Measure',
    customers => tr.isFa ? 'مدیریت مشتریان' : 'Customers',
    settings => tr.isFa ? 'تنظیمات' : 'Settings',
  };

  /// Full page title.
  String title(Tr tr) => switch (this) {
    home => tr.galleryTitle,
    measurements => tr.isFa ? 'ثبت اندازه لباس' : 'Register Measurements',
    customers => tr.isFa ? 'مدیریت مشتریان' : 'Customer Management',
    settings => tr.isFa ? 'تنظیمات برنامه' : 'Settings',
  };

  String description(Tr tr) => switch (this) {
    home => tr.galleryDescription,
    measurements =>
      tr.isFa
          ? 'ثبت مشتری و اندازه‌های بدن'
          : 'Register a customer and body measurements',
    customers =>
      tr.isFa
          ? 'پروفایل مشتریان و سابقهٔ سفارش‌ها'
          : 'Customer profiles and order history',
    settings =>
      tr.isFa
          ? 'زبان، ظاهر، پشتیبان‌گیری و اطلاعات برنامه'
          : 'Language, appearance, backup and app info',
  };
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      for (final section in TailorSection.values)
        GoRoute(
          path: section.path,
          pageBuilder: (_, state) => NoTransitionPage(
            key: state.pageKey,
            child: Workspace(section: section),
          ),
        ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class TailorApp extends ConsumerWidget {
  const TailorApp({super.key, this.showIntro = true});
  final bool showIntro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);
    final language = appearance.language;
    return MaterialApp.router(
      title: 'Quraishi Tailor',
      debugShowCheckedModeBanner: false,
      theme: appearance.theme(Brightness.light),
      darkTheme: appearance.theme(Brightness.dark),
      themeMode: appearance.mode,
      themeAnimationDuration:
          MediaQuery.maybeDisableAnimationsOf(context) == true
          ? Duration.zero
          : Design.transition,
      routerConfig: ref.watch(routerProvider),
      builder: (_, child) => TrScope(
        tr: Tr(language, appearance.unit),
        child: Directionality(
          textDirection: language.direction,
          child: showIntro
              ? SplashGate(child: child ?? const SizedBox())
              : child ?? const SizedBox(),
        ),
      ),
    );
  }
}

class Workspace extends StatelessWidget {
  const Workspace({required this.section, super.key});
  final TailorSection section;

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= Design.tablet;
    final customerPage =
        section == TailorSection.measurements ||
        section == TailorSection.customers;
    const sections = TailorSection.values;
    void select(int index) => context.go(sections[index].path);

    return Scaffold(
      extendBody: true,
      body: AuroraBackground(
        child: SafeArea(
          bottom: wide,
          child: Row(
            children: [
              if (wide) ...[
                _SideRail(
                  section: section,
                  extended: width >= Design.desktop,
                  onSelect: select,
                ),
                const VerticalDivider(width: 1),
              ],
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    customerPage ? 8 : Design.inset,
                    Design.gap,
                    customerPage ? 8 : Design.inset,
                    wide ? Design.inset * 2 : 120,
                  ),
                  children: [
                    ContentWidth(
                      child: Container(
                        constraints: customerPage
                            ? const BoxConstraints(maxWidth: 660)
                            : null,
                        padding: customerPage ? const EdgeInsets.all(10) : null,
                        decoration: customerPage
                            ? BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xff160d23),
                                    Color(0xff371335),
                                    Color(0xff1e0d29),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(24),
                              )
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: Design.inset,
                          children: [
                            if (!wide &&
                                (section == TailorSection.home ||
                                    section == TailorSection.settings))
                              const _BrandBar(),
                            if (section == TailorSection.settings)
                              PageHeader(
                                title: section.title(tr),
                                subtitle: section.description(tr),
                              ),
                            ..._content(context, section, tr),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : GradientNavBar(
              key: const Key('bottom-nav'),
              selected: section.index,
              onSelect: select,
              items: [
                for (final item in sections)
                  (
                    icon: item.icon,
                    activeIcon: item.activeIcon,
                    label: item.label(tr),
                  ),
              ],
            ),
    );
  }

  static List<Widget> _content(
    BuildContext context,
    TailorSection section,
    Tr tr,
  ) => switch (section) {
    TailorSection.home => const [DesignGallery()],
    TailorSection.measurements || TailorSection.customers => [
      CustomerPanel(
        key: ValueKey(section),
        pickMeasurements: section == TailorSection.measurements,
        title: section.title(tr),
        subtitle: section.description(tr),
        onHome: () => context.go(TailorSection.home.path),
      ),
    ],
    TailorSection.settings => const [
      _LanguagePanel(),
      _UnitPanel(),
      AppearancePanel(),
      _BackupSection(),
      _AboutCard(),
    ],
  };
}

class _BrandBar extends StatelessWidget {
  const _BrandBar();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tr = Tr.of(context);
    return Row(
      spacing: 12,
      children: [
        const BrandLogo(size: 44),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr.appName,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: brandOf(context).onFrame,
                ),
              ),
              Text(
                tr.studio,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: brandOf(context).accent,
                  letterSpacing: tr.isFa ? 0 : 2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SideRail extends StatelessWidget {
  const _SideRail({
    required this.section,
    required this.extended,
    required this.onSelect,
  });
  final TailorSection section;
  final bool extended;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    final brand = brandOf(context);
    final dim = brand.onFrame.withValues(alpha: 0.75);
    return NavigationRail(
      scrollable: true,
      backgroundColor: Colors.transparent,
      indicatorColor: brand.gradient.last,
      selectedIconTheme: const IconThemeData(color: Colors.white),
      unselectedIconTheme: IconThemeData(color: dim),
      selectedLabelTextStyle: TextStyle(
        color: brand.onFrame,
        fontWeight: FontWeight.w800,
      ),
      unselectedLabelTextStyle: TextStyle(color: dim),
      extended: extended,
      labelType: extended
          ? NavigationRailLabelType.none
          : NavigationRailLabelType.all,
      selectedIndex: section.index,
      onDestinationSelected: onSelect,
      leading: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            const BrandLogo(size: 48),
            if (extended)
              Text(
                tr.appName,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: brand.onFrame,
                ),
              ),
          ],
        ),
      ),
      destinations: [
        for (final item in TailorSection.values)
          NavigationRailDestination(
            icon: Icon(item.icon),
            selectedIcon: Icon(item.activeIcon),
            label: Text(extended ? item.title(tr) : item.label(tr)),
          ),
      ],
    );
  }
}

class _LanguagePanel extends ConsumerWidget {
  const _LanguagePanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = Tr.of(context);
    final current = ref.watch(appearanceProvider);
    return SectionPanel(
      title: tr.appLanguageLabel,
      icon: Icons.language_rounded,
      child: SegmentedButton<AppLanguage>(
        showSelectedIcon: false,
        selected: {current.language},
        onSelectionChanged: (value) => ref
            .read(appearanceProvider.notifier)
            .change(current.copyWith(language: value.first))
            .catchError((Object _) {
              if (context.mounted) showNotice(context, tr.appearanceSaveFailed);
            }),
        segments: [
          for (final language in AppLanguage.values)
            ButtonSegment(value: language, label: Text(language.nativeName)),
        ],
      ),
    );
  }
}

class _UnitPanel extends ConsumerWidget {
  const _UnitPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = Tr.of(context);
    final current = ref.watch(appearanceProvider);
    return SectionPanel(
      title: tr.isFa ? 'واحد اندازه' : 'Measurement unit',
      icon: Icons.straighten,
      child: SegmentedButton<LengthUnit>(
        showSelectedIcon: false,
        selected: {current.unit},
        onSelectionChanged: (value) => ref
            .read(appearanceProvider.notifier)
            .change(current.copyWith(unit: value.first))
            .catchError((Object _) {
              if (context.mounted) showNotice(context, tr.appearanceSaveFailed);
            }),
        segments: [
          for (final language in LengthUnit.values)
            ButtonSegment(
              value: language,
              label: Text(
                language == LengthUnit.cm ? tr.centimeters : tr.inches,
              ),
            ),
        ],
      ),
    );
  }
}

class _BackupSection extends ConsumerWidget {
  const _BackupSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) => BackupPanel(
    appearance: ref.watch(appearanceProvider).encoded,
    restoreAppearance: (value) =>
        ref.read(appearanceProvider.notifier).change(Appearance.decode(value)),
  );
}

class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tr = Tr.of(context);
    final brand = brandOf(context);
    return Card(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [
              brand.gradient.first.withValues(alpha: 0.18),
              brand.accent.withValues(alpha: 0.06),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Design.inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              Row(
                spacing: 16,
                children: [
                  const BrandLogo(size: 64),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(tr.appName, style: theme.textTheme.titleLarge),
                        Text(
                          tr.versionLine,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Text(
                'Powered by TalkNest\nMade by Ahmad Sahil Qurashi',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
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
      if (mounted) showNotice(context, Tr.of(context).appearanceSaveFailed);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    final current = ref.watch(appearanceProvider);
    final label = Theme.of(context).textTheme.labelLarge;
    return SectionPanel(
      title: tr.appearance,
      icon: Icons.palette_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(tr.colorPalette, style: label),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final palette in Palette.values)
                _PaletteSwatch(
                  palette: palette,
                  label: tr.paletteName(palette),
                  selected: palette == current.palette,
                  onTap: saving
                      ? null
                      : () => change(current.copyWith(palette: palette)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(tr.displayMode, style: label),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            selected: {current.mode},
            onSelectionChanged: saving
                ? null
                : (modes) => change(current.copyWith(mode: modes.first)),
            segments: [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text(tr.modeSystem),
              ),
              ButtonSegment(value: ThemeMode.light, label: Text(tr.modeLight)),
              ButtonSegment(value: ThemeMode.dark, label: Text(tr.modeDark)),
            ],
          ),
        ],
      ),
    );
  }
}

class _PaletteSwatch extends StatelessWidget {
  const _PaletteSwatch({
    required this.palette,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final Palette palette;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: Design.radius,
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const RoundedRectangleBorder(
            borderRadius: Design.radius,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 14, 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: palette.gradient),
                  ),
                  child: selected
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : null,
                ),
                Flexible(child: Text(label)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
