import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show compute, defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/customer_provider.dart';
import '../data/customer_store.dart';
import 'backup_cipher.dart';
import 'verify_snapshot.dart';

enum _Operation { create, verify, restore }

class BackupPanel extends ConsumerStatefulWidget {
  const BackupPanel({
    super.key,
    required this.appearance,
    required this.restoreAppearance,
  });
  final String appearance;
  final Future<void> Function(String) restoreAppearance;
  @override
  ConsumerState<BackupPanel> createState() => _BackupPanelState();
}

class _BackupPanelState extends ConsumerState<BackupPanel> {
  bool busy = false;
  bool needsWorkspace = false;
  String status = '';
  static const type = XTypeGroup(
    label: 'Tailor backup',
    extensions: ['qtbackup'],
    mimeTypes: ['application/octet-stream'],
  );

  Future<void> transfer(_Operation operation) async {
    if (busy) return;
    final creating = operation == _Operation.create;
    setState(() {
      busy = true;
      needsWorkspace = operation != _Operation.verify;
      status = '';
    });
    try {
      final file = creating ? null : await openFile(acceptedTypeGroups: [type]);
      if (!mounted || (!creating && file == null)) return;
      final password = await showDialog<String>(
        context: context,
        builder: (_) => _PasswordDialog(operation: operation),
      );
      if (!mounted || password == null) return;
      if (file != null) {
        if (await file.length() > WorkshopSnapshot.maxBytes + overhead) {
          throw const FormatException('Backup is too large.');
        }
        final data = await unlockBackup(await file.readAsBytes(), password);
        if (!mounted) return;
        if (operation == _Operation.verify) {
          final counts = await compute(verifySnapshot, data);
          status =
              'Backup verified: ${counts.customers} customers, ${counts.orders} orders, ${counts.photos} photos. The current workshop was not changed.';
          return;
        }
        final store = await ref.read(customerStoreProvider.future);
        if (!mounted) return;
        final appearance = store.restoreSnapshot(data);
        status = 'Workshop data restored.';
        try {
          await widget.restoreAppearance(appearance);
        } catch (_) {
          status = 'Workshop restored; appearance could not be updated.';
        }
      } else {
        final store = await ref.read(customerStoreProvider.future);
        if (!mounted) return;
        final bytes = await protectBackup(
          store.snapshot(widget.appearance),
          password,
        );
        if (!mounted) return;
        final name =
            'quraishi-${DateTime.now().millisecondsSinceEpoch}.qtbackup';
        if (kIsWeb) {
          await XFile.fromData(bytes, name: name, mimeType: 'application/octet-stream').saveTo(name);
          status = 'Backup download requested. Copy the downloaded file to your other device.';
          return;
        } else if (defaultTargetPlatform == TargetPlatform.android) {
          final saved = await FlutterFileDialog.saveFile(
            params: SaveFileDialogParams(
              data: bytes,
              fileName: name,
              localOnly: true,
            ),
          );
          if (saved == null || saved.isEmpty) return;
        } else {
          final destination = await getSaveLocation(
            suggestedName: name,
            acceptedTypeGroups: [type],
          );
          if (destination == null) return;
          await XFile.fromData(bytes).saveTo(destination.path);
        }
        status = 'Encrypted backup saved. Keep a copy on another device.';
      }
    } catch (_) {
      status = switch (operation) {
        _Operation.restore => 'Restore failed. Check the password, backup version and file. Existing records were not replaced.',
        _Operation.verify => 'Verification failed. Check the password and file. Keep your previous backup.',
        _Operation.create =>
          'Backup failed. Check free space and the 64 MiB backup limit.',
      };
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (busy && needsWorkspace) ref.watch(customerStoreProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Offline backup', style: Theme.of(context).textTheme.titleLarge),
        const Text(
          'Copy backups by USB. Restore replaces this workshop; it does not merge changes.',
        ),
        FilledButton(
          onPressed: busy ? null : () => transfer(_Operation.create),
          child: const Text('Create encrypted backup'),
        ),
        OutlinedButton(
          onPressed: busy ? null : () => transfer(_Operation.verify),
          child: const Text('Verify backup without restoring'),
        ),
        OutlinedButton(
          onPressed: busy ? null : () => transfer(_Operation.restore),
          child: const Text('Restore from backup'),
        ),
        if (busy) const LinearProgressIndicator(),
        if (status.isNotEmpty) Semantics(liveRegion: true, child: Text(status)),
      ],
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.operation});
  final _Operation operation;
  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  String password = '', confirmation = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(switch (widget.operation) {
      _Operation.create => 'Protect your backup',
      _Operation.verify => 'Verify a backup',
      _Operation.restore => 'Replace local workshop?',
    }),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(switch (widget.operation) {
            _Operation.restore => 'Save a backup of this device first. Restoring overwrites its customers, orders and photos.',
            _Operation.verify => 'A temporary workshop will be used. Your current records will not change.',
            _Operation.create => 'Use a strong password of at least 10 characters. If lost, it cannot be reset.',
          }),
          TextField(
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Backup password'),
            onChanged: (value) => setState(() => password = value),
          ),
          if (widget.operation == _Operation.create)
            TextField(
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Confirm password'),
              onChanged: (value) => setState(() => confirmation = value),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed:
            password.length >= 10 &&
                (widget.operation != _Operation.create ||
                    confirmation == password)
            ? () => Navigator.pop(context, password)
            : null,
        child: Text(switch (widget.operation) {
          _Operation.create => 'Create backup',
          _Operation.verify => 'Verify backup',
          _Operation.restore => 'Replace and restore',
        }),
      ),
    ],
  );
}
