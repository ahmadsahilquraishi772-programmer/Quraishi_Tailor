import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart' show SharePlus;

import '../data/customer_provider.dart';
import '../data/customer_store.dart';
import 'share_design.dart';
import 'design_png.dart';
import 'capture_design.dart';

enum _DesignAction { rename, share, delete }

class DesignGallery extends ConsumerStatefulWidget {
  const DesignGallery({super.key});
  @override
  ConsumerState<DesignGallery> createState() => _DesignGalleryState();
}

class _DesignGalleryState extends ConsumerState<DesignGallery> {
  bool expanded = false;
  bool busy = false;
  String message = '';
  int offset = 0;
  DesignSort sort = DesignSort.newest;
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  bool isCurrent(CustomerStore store) =>
      mounted &&
      identical(ref.read(customerStoreProvider).asData?.value, store);

  Future<void> add(CustomerStore store, {bool camera = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      if (camera) {
        final saved = await captureDesign(
          store: store,
          isCurrent: () => isCurrent(store),
          confirm: (thumb) async =>
              await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Save this design photo?'),
                  content: Image.memory(thumb, fit: BoxFit.contain),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Save photo'),
                    ),
                  ],
                ),
              ) ??
              false,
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
        final thumb = await designPng(bytes, maxEdge: 180);
        if (!isCurrent(store)) {
          return;
        }
        store.addDesign(file.name, bytes, thumb);
      }
      if (!isCurrent(store)) return;
      search.clear();
      offset = 0;
      message = 'Design saved on this device.';
    } on PlatformException {
      message = camera
          ? 'Camera unavailable. Check camera access or import a photo instead.'
          : 'Could not open the selected file.';
    } catch (_) {
      message =
          'Import failed. Choose a JPEG or PNG up to 8 MB and 32 megapixels.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void preview(CustomerStore store, DesignTile design) {
    try {
      final bytes = store.designImage(design.id);
      if (bytes == null) throw StateError('Unavailable');
      showDialog<void>(
        context: context,
        builder: (context) => Dialog.fullscreen(
          child: Scaffold(
            appBar: AppBar(
              title: Text(design.name),
              leading: CloseButton(onPressed: () => Navigator.pop(context)),
            ),
            body: Center(
              child: InteractiveViewer(
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
          ),
        ),
      );
    } catch (_) {
      setState(() => message = 'Could not open this design.');
    }
  }

  Future<void> share(CustomerStore store, DesignTile design) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final params = await prepareDesignShare(store, design.id);
      if (!mounted ||
          !identical(ref.read(customerStoreProvider).asData?.value, store)) {
        return;
      }
      await SharePlus.instance.share(params);
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'Could not share this design. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> manage(
    CustomerStore store,
    DesignTile design, {
    required bool remove,
  }) async {
    var name = design.name;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(remove ? 'Delete design?' : 'Rename design'),
        content: remove
            ? Text(
                'Remove “${design.name}” from this device? This cannot be undone.',
              )
            : TextFormField(
                initialValue: name,
                maxLength: 255,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Design name'),
                onChanged: (value) => name = value,
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(remove ? 'Delete' : 'Save'),
          ),
        ],
      ),
    );
    if (accepted != true ||
        !mounted ||
        !identical(ref.read(customerStoreProvider).asData?.value, store)) {
      return;
    }
    try {
      if (remove) {
        store.deleteDesign(design.id);
      } else {
        store.renameDesign(design.id, name);
      }
      setState(() {
        offset = 0;
        message = remove
            ? 'Design deleted from this device.'
            : 'Design renamed.';
      });
    } on FormatException catch (failure) {
      setState(() => message = failure.message);
    } catch (_) {
      setState(() => message = 'Could not update this design.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!expanded) {
      return OutlinedButton.icon(
        onPressed: () => setState(() => expanded = true),
        icon: const Icon(Icons.photo_library_outlined),
        label: const Text('Design gallery'),
      );
    }
    final database = ref.watch(customerStoreProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(
          onPressed: busy ? null : () => setState(() => expanded = false),
          child: const Text('Close gallery'),
        ),
        database.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(customerStoreProvider),
            child: const Text('Gallery unavailable. Retry'),
          ),
          data: (store) {
            List<DesignTile> rows;
            try {
              rows = store.designs(search.text, offset, sort: sort);
            } on Exception {
              return const Text('Could not read local designs.');
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: busy ? null : () => add(store),
                  child: const Text('Import design photo'),
                ),
                if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => add(store, camera: true),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Take design photo'),
                  ),
                TextField(
                  controller: search,
                  onChanged: (_) => setState(() => offset = 0),
                  decoration: const InputDecoration(
                    labelText: 'Search designs',
                  ),
                ),
                DropdownButton<DesignSort>(
                  value: sort,
                  items: const [
                    DropdownMenuItem(
                      value: DesignSort.newest,
                      child: Text('Newest first'),
                    ),
                    DropdownMenuItem(
                      value: DesignSort.name,
                      child: Text('Sort by name'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        sort = value;
                        offset = 0;
                      });
                    }
                  },
                ),
                if (message.isNotEmpty)
                  Semantics(liveRegion: true, child: Text(message)),
                if (rows.isEmpty) const Text('No designs on this page.'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final design in rows)
                      SizedBox(
                        width: 128,
                        child: Column(
                          children: [
                            TextButton(
                              onPressed: () => preview(store, design),
                              child: Column(
                                children: [
                                  Image.memory(
                                    design.thumbnail,
                                    height: 96,
                                    fit: BoxFit.contain,
                                  ),
                                  Text(
                                    design.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<_DesignAction>(
                              enabled: !busy,
                              tooltip: 'Manage ${design.name}',
                              onSelected: (action) =>
                                  action == _DesignAction.share
                                  ? share(store, design)
                                  : manage(
                                      store,
                                      design,
                                      remove: action == _DesignAction.delete,
                                    ),
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: _DesignAction.rename,
                                  child: Text('Rename'),
                                ),
                                PopupMenuItem(
                                  value: _DesignAction.share,
                                  child: Text('Share image'),
                                ),
                                PopupMenuItem(
                                  value: _DesignAction.delete,
                                  child: Text('Delete'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (offset > 0)
                  TextButton(
                    onPressed: () =>
                        setState(() => offset -= CustomerStore.designPageSize),
                    child: const Text('Previous designs'),
                  ),
                if (rows.length == CustomerStore.designPageSize)
                  TextButton(
                    onPressed: () =>
                        setState(() => offset += CustomerStore.designPageSize),
                    child: const Text('More designs'),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
