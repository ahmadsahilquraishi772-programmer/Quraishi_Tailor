import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart' show SharePlus;

import '../data/customer_provider.dart';
import '../data/customer_store.dart';
import '../design/appearance.dart';
import '../design/components.dart';
import '../design/strings.dart';
import 'capture_design.dart';
import 'design_png.dart';
import 'share_design.dart';

enum _DesignAction { view, favorite, category, rename, share, delete }

bool get _hasCamera =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

IconData categoryIcon(DesignCategory? category) => switch (category) {
  null => Icons.apps_rounded,
  DesignCategory.local => Icons.checkroom_rounded,
  DesignCategory.women => Icons.woman_rounded,
  DesignCategory.men => Icons.man_rounded,
  DesignCategory.formal => Icons.auto_awesome_rounded,
  DesignCategory.other => Icons.category_outlined,
};

/// What the user picked in the "add new photo" sheet.
typedef _AddChoice = ({bool camera, DesignCategory category});

/// Home page: the workshop's design showcase.
class DesignGallery extends ConsumerStatefulWidget {
  const DesignGallery({super.key});
  @override
  ConsumerState<DesignGallery> createState() => _DesignGalleryState();
}

class _DesignGalleryState extends ConsumerState<DesignGallery> {
  final search = TextEditingController();
  bool busy = false;
  int offset = 0;
  DesignSort sort = DesignSort.newest;
  DesignCategory? category;
  bool favoritesOnly = false;

  // Rows are cached so typing or rebuilding never re-reads and re-decodes
  // thumbnails unless the query, page, filter or data actually changed.
  int _revision = 0;
  Object? _cacheKey;
  List<DesignTile> _cache = const [];

  Tr get tr => Tr.of(context);

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  List<DesignTile> rowsFor(CustomerStore store) {
    final key = (
      store,
      search.text.trim(),
      offset,
      sort,
      category,
      favoritesOnly,
      _revision,
    );
    if (key != _cacheKey) {
      _cache = store.designs(
        search.text,
        offset,
        sort: sort,
        category: category,
        favoritesOnly: favoritesOnly,
      );
      _cacheKey = key;
    }
    return _cache;
  }

  void refresh({bool firstPage = true}) => setState(() {
    _revision++;
    if (firstPage) offset = 0;
  });

  void filter({DesignCategory? category, bool favorites = false}) =>
      setState(() {
        this.category = category;
        favoritesOnly = favorites;
        offset = 0;
      });

  bool isCurrent(CustomerStore store) =>
      mounted &&
      identical(ref.read(customerStoreProvider).asData?.value, store);

  /// Builds the message only if the gallery is still on screen.
  void notify(String Function(Tr tr) message) {
    if (mounted) showNotice(context, message(tr));
  }

  Future<void> chooseSource(CustomerStore store) async {
    if (busy) return;
    final choice = await showModalBottomSheet<_AddChoice>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AddDesignSheet(
        camera: _hasCamera,
        initial: category ?? DesignCategory.other,
      ),
    );
    if (choice != null && mounted) {
      await add(store, camera: choice.camera, category: choice.category);
    }
  }

  Future<void> add(
    CustomerStore store, {
    required bool camera,
    required DesignCategory category,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (camera) {
        final saved = await captureDesign(
          store: store,
          isCurrent: () => isCurrent(store),
          confirm: confirmCapture,
          category: category,
        );
        if (!saved) return;
      } else {
        const types = XTypeGroup(
          label: 'Design photos',
          extensions: ['jpg', 'jpeg', 'png'],
          mimeTypes: ['image/jpeg', 'image/png'],
          uniformTypeIdentifiers: ['public.jpeg', 'public.png'],
        );
        final file = await openFile(acceptedTypeGroups: [types]);
        if (!mounted || file == null) return;
        if (await file.length() > CustomerStore.maxImageBytes) {
          throw const FormatException();
        }
        final bytes = await file.readAsBytes();
        final thumb = await designPng(bytes, maxEdge: thumbnailEdge);
        if (!isCurrent(store)) return;
        store.addDesign(file.name, bytes, thumb, category: category);
      }
      if (!isCurrent(store)) return;
      search.clear();
      refresh();
      notify((t) => t.designSaved);
    } on PlatformException {
      notify((t) => camera ? t.cameraUnavailable : t.fileOpenFailed);
    } catch (_) {
      notify((t) => t.importFailed);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirmCapture(Uint8List thumb) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(tr.savePhotoTitle),
          content: ClipRRect(
            borderRadius: Design.radius,
            child: Image.memory(thumb, fit: BoxFit.contain),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(tr.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(tr.savePhoto),
            ),
          ],
        ),
      ) ??
      false;

  void open(CustomerStore store, List<DesignTile> rows, int index) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => _DesignViewer(
          store: store,
          designs: rows,
          initial: index,
          onShare: (design) => share(store, design),
        ),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  Future<void> share(CustomerStore store, DesignTile design) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final params = await prepareDesignShare(store, design.id);
      if (!isCurrent(store)) return;
      await SharePlus.instance.share(params);
    } catch (_) {
      notify((t) => t.shareFailed);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void update(CustomerStore store, VoidCallback change, {String? message}) {
    try {
      change();
      refresh(firstPage: false);
      if (message != null) notify((_) => message);
    } on FormatException catch (failure) {
      notify((t) => t.isFa ? t.designUpdateFailed : failure.message);
    } catch (_) {
      notify((t) => t.designUpdateFailed);
    }
  }

  Future<void> rename(CustomerStore store, DesignTile design) async {
    var name = design.name;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: const Icon(Icons.edit_outlined),
        title: Text(tr.renameDesign),
        content: TextFormField(
          initialValue: name,
          maxLength: 255,
          autofocus: true,
          decoration: InputDecoration(labelText: tr.designName),
          onChanged: (value) => name = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(tr.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(tr.save),
          ),
        ],
      ),
    );
    if (accepted != true || !isCurrent(store)) return;
    update(
      store,
      () => store.renameDesign(design.id, name),
      message: tr.designUpdated,
    );
  }

  Future<void> recategorize(CustomerStore store, DesignTile design) async {
    final picked = await showModalBottomSheet<DesignCategory>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Text(
                tr.changeCategory,
                textAlign: TextAlign.center,
                style: Theme.of(sheet).textTheme.titleLarge,
              ),
              _CategoryPicker(
                selected: design.category,
                onChanged: (value) => Navigator.pop(sheet, value),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked == design.category || !isCurrent(store)) {
      return;
    }
    update(
      store,
      () => store.updateDesign(design.id, category: picked),
      message: tr.designUpdated,
    );
  }

  Future<void> remove(CustomerStore store, DesignTile design) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: const Icon(Icons.delete_outline_rounded),
        title: Text(tr.deleteDesignTitle),
        content: Text(tr.deleteDesignBody(design.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(tr.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialog).colorScheme.error,
              foregroundColor: Theme.of(dialog).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(tr.delete),
          ),
        ],
      ),
    );
    if (accepted != true || !isCurrent(store)) return;
    update(
      store,
      () => store.deleteDesign(design.id),
      message: tr.designDeleted,
    );
  }

  void act(
    CustomerStore store,
    List<DesignTile> rows,
    int index,
    _DesignAction action,
  ) {
    final design = rows[index];
    switch (action) {
      case _DesignAction.view:
        open(store, rows, index);
      case _DesignAction.favorite:
        update(
          store,
          () => store.updateDesign(design.id, favorite: !design.favorite),
        );
      case _DesignAction.category:
        recategorize(store, design);
      case _DesignAction.rename:
        rename(store, design);
      case _DesignAction.share:
        share(store, design);
      case _DesignAction.delete:
        remove(store, design);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    return ref
        .watch(customerStoreProvider)
        .when(
          skipLoadingOnReload: true,
          loading: () => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Design.inset,
            children: const [_GalleryHero(), _GridSkeleton()],
          ),
          error: (_, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Design.inset,
            children: [
              const _GalleryHero(),
              EmptyState(
                icon: Icons.cloud_off_outlined,
                title: tr.storageUnavailable,
                message: tr.storageUnavailableBody,
                action: FilledButton(
                  onPressed: () => ref.invalidate(customerStoreProvider),
                  child: Text(tr.retry),
                ),
              ),
            ],
          ),
          data: (store) {
            List<DesignTile> rows;
            try {
              rows = rowsFor(store);
            } on Exception {
              return StatusMessage(tr.designsLoadFailed);
            }
            final filtering =
                search.text.trim().isNotEmpty ||
                category != null ||
                favoritesOnly;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                _GalleryHero(
                  busy: busy,
                  onAdd: () => chooseSource(store),
                ),
                _Toolbar(
                  search: search,
                  sort: sort,
                  onSearch: () => setState(() => offset = 0),
                  onSort: (value) => setState(() {
                    sort = value;
                    offset = 0;
                  }),
                ),
                _CategoryBar(
                  category: category,
                  favoritesOnly: favoritesOnly,
                  onCategory: (value) => filter(category: value),
                  onFavorites: () => filter(favorites: true),
                ),
                if (rows.isEmpty)
                  EmptyState(
                    icon: filtering
                        ? Icons.search_off_rounded
                        : Icons.photo_library_outlined,
                    title: filtering ? tr.noDesignsTitle : tr.emptyGalleryTitle,
                    message: filtering ? tr.noDesignsBody : tr.emptyGalleryBody,
                    action: filtering
                        ? null
                        : FilledButton.icon(
                            onPressed: busy ? null : () => chooseSource(store),
                            icon: const Icon(Icons.add_photo_alternate_outlined),
                            label: Text(tr.addDesign),
                          ),
                  )
                else
                  _DesignGrid(
                    designs: rows,
                    enabled: !busy,
                    onOpen: (index) => open(store, rows, index),
                    onAction: (index, action) =>
                        act(store, rows, index, action),
                  ),
                Pager(
                  offset: offset,
                  pageSize: CustomerStore.designPageSize,
                  rowCount: rows.length,
                  nextLabel: tr.more,
                  onChanged: (value) => setState(() => offset = value),
                ),
              ],
            );
          },
        );
  }
}

class _GalleryHero extends StatelessWidget {
  const _GalleryHero({this.busy = false, this.onAdd});
  final bool busy;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final brand = brandOf(context);
    final text = Theme.of(context).textTheme;
    final tr = Tr.of(context);
    const radius = BorderRadius.all(Radius.circular(28));
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color.lerp(Design.night, brand.gradient.first, 0.55)!,
            brand.gradient.first,
            brand.gradient.last,
          ],
          begin: AlignmentDirectional.centerEnd,
          end: AlignmentDirectional.centerStart,
        ),
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: brand.glow,
            blurRadius: 32,
            spreadRadius: -8,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            const PositionedDirectional(
              start: -40,
              bottom: -50,
              child: Icon(
                Icons.content_cut_rounded,
                size: 200,
                color: Color(0x14ffffff),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Row(
                spacing: 18,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Text(
                          tr.galleryKicker,
                          style: text.labelLarge?.copyWith(
                            color: brand.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          tr.galleryTitle,
                          style: text.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          tr.galleryDescription,
                          style: text.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                        if (onAdd != null) ...[
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Design.night,
                              minimumSize: const Size(0, 46),
                            ),
                            onPressed: busy ? null : onAdd,
                            icon: const Icon(Icons.add_a_photo_outlined),
                            label: Text(tr.addDesign),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const BrandLogo(size: 104, glow: false),
                ],
              ),
            ),
            if (busy)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: LinearProgressIndicator(
                  color: Colors.white,
                  backgroundColor: Colors.transparent,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.search,
    required this.sort,
    required this.onSearch,
    required this.onSort,
  });
  final TextEditingController search;
  final DesignSort sort;
  final VoidCallback onSearch;
  final ValueChanged<DesignSort> onSort;

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: TextField(
            controller: search,
            onChanged: (_) => onSearch(),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: tr.searchDesigns,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: tr.close,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        search.clear();
                        onSearch();
                      },
                    ),
            ),
          ),
        ),
        IconButton.filledTonal(
          tooltip: sort == DesignSort.newest ? tr.byName : tr.newestFirst,
          style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
          onPressed: () => onSort(
            sort == DesignSort.newest ? DesignSort.name : DesignSort.newest,
          ),
          icon: Icon(
            sort == DesignSort.newest
                ? Icons.schedule_rounded
                : Icons.sort_by_alpha_rounded,
          ),
        ),
      ],
    );
  }
}

/// Square category tiles, like the mockup: icon above label.
class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.category,
    required this.favoritesOnly,
    required this.onCategory,
    required this.onFavorites,
  });
  final DesignCategory? category;
  final bool favoritesOnly;
  final ValueChanged<DesignCategory?> onCategory;
  final VoidCallback onFavorites;

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    return SizedBox(
      height: 84,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _CategoryTile(
            icon: categoryIcon(null),
            label: tr.all,
            selected: category == null && !favoritesOnly,
            onTap: () => onCategory(null),
          ),
          for (final value in DesignCategory.values)
            _CategoryTile(
              icon: categoryIcon(value),
              label: tr.category(value),
              selected: category == value,
              onTap: () => onCategory(value),
            ),
          _CategoryTile(
            icon: Icons.favorite_rounded,
            label: tr.favorites,
            selected: favoritesOnly,
            onTap: onFavorites,
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final brand = brandOf(context);
    final color = selected ? Colors.white : scheme.onSurface;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 10),
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          child: AnimatedContainer(
            duration: Design.transition,
            width: 72,
            decoration: BoxDecoration(
              gradient: selected ? brand.linear : null,
              color: selected ? null : scheme.surfaceContainerHigh,
              borderRadius: const BorderRadius.all(Radius.circular(18)),
              border: Border.all(
                color: selected
                    ? Colors.transparent
                    : scheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 6,
              children: [
                Icon(
                  icon,
                  color: selected ? Colors.white : brand.gradient.first,
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({required this.selected, required this.onChanged});
  final DesignCategory selected;
  final ValueChanged<DesignCategory> onChanged;

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final value in DesignCategory.values)
          ChoiceChip(
            avatar: Icon(categoryIcon(value), size: 18),
            label: Text(tr.category(value)),
            selected: value == selected,
            showCheckmark: false,
            onSelected: (_) => onChanged(value),
          ),
      ],
    );
  }
}

class _DesignGrid extends StatelessWidget {
  const _DesignGrid({
    required this.designs,
    required this.enabled,
    required this.onOpen,
    required this.onAction,
  });
  final List<DesignTile> designs;
  final bool enabled;
  final ValueChanged<int> onOpen;
  final void Function(int index, _DesignAction action) onAction;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: designs.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: (constraints.maxWidth / 112).floor().clamp(2, 6),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemBuilder: (context, index) => _Entrance(
        key: ValueKey(designs[index].id),
        delay: index,
        child: _DesignCard(
          design: designs[index],
          enabled: enabled,
          onOpen: () => onOpen(index),
          onAction: (action) => onAction(index, action),
        ),
      ),
    ),
  );
}

/// One-shot fade-and-rise, staggered by position.
class _Entrance extends StatelessWidget {
  const _Entrance({super.key, required this.delay, required this.child});
  final int delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + 45 * delay.clamp(0, 12)),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 24 * (1 - value)),
          child: child,
        ),
      ),
    );
  }
}

class _DesignCard extends StatelessWidget {
  const _DesignCard({
    required this.design,
    required this.enabled,
    required this.onOpen,
    required this.onAction,
  });
  final DesignTile design;
  final bool enabled;
  final VoidCallback onOpen;
  final ValueChanged<_DesignAction> onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tr = Tr.of(context);
    String label(_DesignAction action) => switch (action) {
      _DesignAction.view => tr.view,
      _DesignAction.favorite =>
        design.favorite ? tr.removeFavorite : tr.addFavorite,
      _DesignAction.category => tr.changeCategory,
      _DesignAction.rename => tr.rename,
      _DesignAction.share => tr.shareImage,
      _DesignAction.delete => tr.delete,
    };
    IconData icon(_DesignAction action) => switch (action) {
      _DesignAction.view => Icons.open_in_full_rounded,
      _DesignAction.favorite =>
        design.favorite ? Icons.heart_broken_outlined : Icons.favorite_border,
      _DesignAction.category => Icons.category_outlined,
      _DesignAction.rename => Icons.edit_outlined,
      _DesignAction.share => Icons.ios_share_rounded,
      _DesignAction.delete => Icons.delete_outline_rounded,
    };
    return Material(
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: 'design-${design.id}',
              child: Image.memory(
                design.thumbnail,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
                semanticLabel: design.name,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.broken_image_outlined, size: 32),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.45, 1],
                  colors: [Color(0x00000000), Color(0xd0000000)],
                ),
              ),
            ),
            PositionedDirectional(
              start: 10,
              end: 40,
              bottom: 10,
              child: Text(
                design.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  height: 1.25,
                ),
              ),
            ),
            PositionedDirectional(
              end: 4,
              bottom: 4,
              child: IconButton(
                tooltip: design.favorite ? tr.removeFavorite : tr.addFavorite,
                visualDensity: VisualDensity.compact,
                onPressed: enabled
                    ? () => onAction(_DesignAction.favorite)
                    : null,
                icon: Icon(
                  design.favorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: design.favorite
                      ? const Color(0xffff4d8d)
                      : Colors.white,
                  size: 20,
                ),
              ),
            ),
            PositionedDirectional(
              top: 4,
              end: 4,
              child: Material(
                color: Colors.black.withValues(alpha: 0.35),
                shape: const CircleBorder(),
                child: PopupMenuButton<_DesignAction>(
                  enabled: enabled,
                  tooltip: tr.manage(design.name),
                  iconSize: 20,
                  icon: const Icon(Icons.more_horiz, color: Colors.white),
                  onSelected: onAction,
                  itemBuilder: (_) => [
                    for (final action in _DesignAction.values)
                      PopupMenuItem(
                        value: action,
                        child: Row(
                          spacing: 12,
                          children: [
                            Icon(icon(action), size: 20),
                            Text(label(action)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridSkeleton extends StatelessWidget {
  const _GridSkeleton();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHigh;
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 0.72,
      children: [
        for (var i = 0; i < 6; i++)
          DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.all(Radius.circular(20)),
            ),
          ),
      ],
    );
  }
}

class _AddDesignSheet extends StatefulWidget {
  const _AddDesignSheet({required this.camera, required this.initial});
  final bool camera;
  final DesignCategory initial;

  @override
  State<_AddDesignSheet> createState() => _AddDesignSheetState();
}

class _AddDesignSheetState extends State<_AddDesignSheet> {
  late DesignCategory category = widget.initial;

  void pick(bool camera) =>
      Navigator.pop<_AddChoice>(context, (camera: camera, category: category));

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              tr.addPhotoTitle,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            Text(tr.categoryLabel, style: theme.textTheme.labelLarge),
            _CategoryPicker(
              selected: category,
              onChanged: (value) => setState(() => category = value),
            ),
            const SizedBox(height: 4),
            if (widget.camera)
              _SheetOption(
                icon: Icons.photo_camera_outlined,
                title: tr.takePhoto,
                subtitle: tr.takePhotoHint,
                onTap: () => pick(true),
              ),
            _SheetOption(
              icon: Icons.photo_library_outlined,
              title: tr.choosePhoto,
              subtitle: tr.choosePhotoHint,
              onTap: () => pick(false),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: IconBadge(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );
}

/// Full-screen, swipeable, zoomable viewer for the current page of designs.
class _DesignViewer extends StatefulWidget {
  const _DesignViewer({
    required this.store,
    required this.designs,
    required this.initial,
    required this.onShare,
  });
  final CustomerStore store;
  final List<DesignTile> designs;
  final int initial;
  final ValueChanged<DesignTile> onShare;

  @override
  State<_DesignViewer> createState() => _DesignViewerState();
}

class _DesignViewerState extends State<_DesignViewer> {
  late final pages = PageController(initialPage: widget.initial);
  late int index = widget.initial;
  bool zoomed = false;
  final _images = <int, Uint8List?>{};

  Uint8List? imageFor(DesignTile design) =>
      _images.putIfAbsent(design.id, () {
        try {
          return widget.store.designImage(design.id);
        } catch (_) {
          return null;
        }
      });

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    final design = widget.designs[index];
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: pages,
            physics: zoomed ? const NeverScrollableScrollPhysics() : null,
            itemCount: widget.designs.length,
            onPageChanged: (page) => setState(() {
              index = page;
              zoomed = false;
            }),
            itemBuilder: (context, page) {
              final item = widget.designs[page];
              final bytes = imageFor(item);
              return _ZoomPage(
                onZoom: (value) => setState(() => zoomed = value),
                child: Hero(
                  tag: 'design-${item.id}',
                  child: bytes == null
                      ? Center(
                          child: Text(
                            tr.designOpenFailed,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        )
                      : Image.memory(
                          bytes,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          semanticLabel: item.name,
                        ),
                ),
              );
            },
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                spacing: 8,
                children: [
                  _GlassButton(
                    tooltip: tr.close,
                    icon: Icons.close_rounded,
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          design.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          tr.category(design.category),
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  _GlassButton(
                    tooltip: tr.shareImage,
                    icon: Icons.ios_share_rounded,
                    onPressed: () => widget.onShare(design),
                  ),
                ],
              ),
            ),
          ),
          if (widget.designs.length > 1)
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0x66000000),
                    borderRadius: BorderRadius.all(Radius.circular(20)),
                  ),
                  child: Text(
                    '${tr.n(index + 1)} / ${tr.n(widget.designs.length)}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: Colors.black.withValues(alpha: 0.4),
      foregroundColor: Colors.white,
    ),
    icon: Icon(icon),
  );
}

/// Pinch or double-tap to zoom; reports zoom so the pager can lock swiping.
class _ZoomPage extends StatefulWidget {
  const _ZoomPage({required this.onZoom, required this.child});
  final ValueChanged<bool> onZoom;
  final Widget child;

  @override
  State<_ZoomPage> createState() => _ZoomPageState();
}

class _ZoomPageState extends State<_ZoomPage> {
  final transform = TransformationController();
  bool zoomed = false;
  Offset tap = Offset.zero;

  @override
  void initState() {
    super.initState();
    transform.addListener(() {
      final next = transform.value.getMaxScaleOnAxis() > 1.01;
      if (next != zoomed) {
        zoomed = next;
        widget.onZoom(next);
      }
    });
  }

  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  void toggle() {
    const s = 2.5;
    transform.value = zoomed
        ? Matrix4.identity()
        : Matrix4(
            s, 0, 0, 0, //
            0, s, 0, 0, //
            0, 0, 1, 0, //
            -tap.dx * (s - 1), -tap.dy * (s - 1), 0, 1, //
          );
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTapDown: (details) => tap = details.localPosition,
    onDoubleTap: toggle,
    child: InteractiveViewer(
      transformationController: transform,
      minScale: 1,
      maxScale: 5,
      child: Center(child: widget.child),
    ),
  );
}
