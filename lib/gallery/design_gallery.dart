import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/customer_provider.dart';
import '../data/customer_store.dart';

Future<Uint8List> _thumbnail(Uint8List bytes) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width * descriptor.height > 32000000) {
        throw const FormatException();
      }
      final codec = await descriptor.instantiateCodec(
        targetWidth: descriptor.width >= descriptor.height ? 180 : null,
        targetHeight: descriptor.height > descriptor.width ? 180 : null,
      );
      try {
        final frame = await codec.getNextFrame();
        try {
          final data = await frame.image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          if (data == null) throw const FormatException();
          return data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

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
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> add(CustomerStore store) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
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
      final thumb = await _thumbnail(bytes);
      if (!mounted ||
          !identical(ref.read(customerStoreProvider).asData?.value, store)) {
        return;
      }
      store.addDesign(file.name, bytes, thumb);
      search.clear();
      offset = 0;
      message = 'Design saved on this device.';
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
              rows = store.designs(search.text, offset);
            } on Exception {
              return const Text('Could not read local designs.');
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: busy ? null : () => add(store),
                  child: Text(busy ? 'Importing…' : 'Import design photo'),
                ),
                TextField(
                  controller: search,
                  onChanged: (_) => setState(() => offset = 0),
                  decoration: const InputDecoration(
                    labelText: 'Search designs',
                  ),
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
                        child: TextButton(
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
