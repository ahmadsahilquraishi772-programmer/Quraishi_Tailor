import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show compute, defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/customer_provider.dart';
import '../data/customer_store.dart';
import '../design/appearance.dart';
import '../design/components.dart';
import '../design/strings.dart';
import 'backup_cipher.dart';
import 'verify_snapshot.dart';

enum _Operation { create, verify, restore }

String formatBytes(int bytes) => bytes < 1024
    ? '$bytes B'
    : bytes < 1024 * 1024
    ? '${(bytes / 1024).toStringAsFixed(1)} KB'
    : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

String formatDate(DateTime when) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${when.year}-${two(when.month)}-${two(when.day)} '
      '${two(when.hour)}:${two(when.minute)}';
}

/// Remembers when the last backup was made on this device.
abstract final class _LastBackup {
  static const _key = 'backup.last.v1';

  static Future<DateTime?> load() async {
    try {
      final saved = await SharedPreferencesAsync().getString(_key);
      return saved == null ? null : DateTime.tryParse(saved)?.toLocal();
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(DateTime when) async {
    try {
      await SharedPreferencesAsync().setString(
        _key,
        when.toUtc().toIso8601String(),
      );
    } catch (_) {
      // Only a convenience reminder; the backup itself already succeeded.
    }
  }
}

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
  bool failed = false;
  String stage = '';
  String status = '';
  DateTime? lastBackup;
  static const type = XTypeGroup(
    label: 'Tailor backup',
    extensions: ['qtbackup'],
    mimeTypes: ['application/octet-stream'],
  );

  @override
  void initState() {
    super.initState();
    _LastBackup.load().then((when) {
      if (mounted && when != null) setState(() => lastBackup = when);
    });
  }

  void step(String label) {
    if (mounted) setState(() => stage = label);
  }

  Future<void> transfer(_Operation operation) async {
    if (busy) return;
    final tr = Tr.of(context);
    setState(() {
      busy = true;
      failed = false;
      stage = '';
      status = '';
    });
    try {
      switch (operation) {
        case _Operation.create:
          await create(tr);
        case _Operation.verify:
        case _Operation.restore:
          await inspect(tr, restore: operation == _Operation.restore);
      }
    } catch (_) {
      failed = true;
      status = switch (operation) {
        _Operation.restore => tr.restoreFailed,
        _Operation.verify => tr.verifyFailed,
        _Operation.create => tr.backupFailed,
      };
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          stage = '';
        });
      }
    }
  }

  Future<void> create(Tr tr) async {
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _PasswordDialog(operation: _Operation.create),
    );
    if (!mounted || password == null) return;
    step(tr.stepCollect);
    final store = await ref.read(customerStoreProvider.future);
    if (!mounted) return;
    final contents = store.contents;
    final snapshot = store.snapshot(widget.appearance);
    step(tr.stepPack);
    final bytes = await protectBackup(snapshot, password);
    if (!mounted) return;
    step(tr.stepSave);
    final now = DateTime.now();
    final name =
        'QuraishiTailor-backup-${formatDate(now).replaceAll(RegExp('[^0-9]'), '')}.qtbackup';
    if (!await _saveFile(name, bytes) || !mounted) return;
    await _LastBackup.save(now);
    if (!mounted) return;
    setState(() => lastBackup = now);
    status = kIsWeb ? tr.backupDownloaded : tr.backupSaved;
    await showDialog<bool>(
      context: context,
      builder: (_) => _SummaryDialog(
        icon: Icons.cloud_done_outlined,
        title: tr.backupCreated,
        rows: [
          (tr.file, name),
          ..._contentRows(
            tr,
            customers: contents.customers,
            measurements: contents.measurements,
            orders: contents.orders,
            photos: contents.photos,
          ),
          (tr.dataSize, formatBytes(snapshot.length)),
          (
            tr.backupFile,
            '${formatBytes(bytes.length)} (${_saving(tr, snapshot.length, bytes.length)})',
          ),
        ],
        confirmLabel: tr.done,
      ),
    );
  }

  Future<bool> _saveFile(String name, Uint8List bytes) async {
    if (kIsWeb) {
      await XFile.fromData(
        bytes,
        name: name,
        mimeType: 'application/octet-stream',
      ).saveTo(name);
      return true;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      final saved = await FlutterFileDialog.saveFile(
        params: SaveFileDialogParams(
          data: bytes,
          fileName: name,
          localOnly: true,
        ),
      );
      return saved != null && saved.isNotEmpty;
    }
    final destination = await getSaveLocation(
      suggestedName: name,
      acceptedTypeGroups: [type],
    );
    if (destination == null) return false;
    await XFile.fromData(bytes).saveTo(destination.path);
    return true;
  }

  /// Opens a backup, checks it in a temporary database and shows what it
  /// contains. For a restore, nothing is replaced until the user confirms.
  Future<void> inspect(Tr tr, {required bool restore}) async {
    final file = await openFile(acceptedTypeGroups: [type]);
    if (!mounted || file == null) return;
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(
        operation: restore ? _Operation.restore : _Operation.verify,
      ),
    );
    if (!mounted || password == null) return;
    if (await file.length() > WorkshopSnapshot.maxBytes + overhead) {
      throw const FormatException('Backup is too large.');
    }
    step(tr.stepUnlock);
    final data = await unlockBackup(await file.readAsBytes(), password);
    if (!mounted) return;
    step(tr.stepCheck);
    final info = await compute(verifySnapshot, data);
    if (!mounted) return;
    final rows = [
      (tr.file, file.name),
      if (info.createdAt case final createdAt?)
        (tr.created, tr.dateTime(createdAt)),
      ..._contentRows(
        tr,
        customers: info.customers,
        measurements: info.measurements,
        orders: info.orders,
        photos: info.photos,
      ),
    ];
    if (!restore) {
      status = tr.verifiedStatus;
      await showDialog<bool>(
        context: context,
        builder: (_) => _SummaryDialog(
          icon: Icons.verified_outlined,
          title: tr.backupVerified,
          rows: rows,
          confirmLabel: tr.done,
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _SummaryDialog(
        icon: Icons.settings_backup_restore_rounded,
        title: tr.restoreQuestion,
        rows: rows,
        warning: tr.restoreWarning,
        cancelLabel: tr.cancel,
        confirmLabel: tr.replaceRestore,
        destructive: true,
      ),
    );
    if (confirmed != true || !mounted) return;
    step(tr.stepRestore);
    final store = await ref.read(customerStoreProvider.future);
    if (!mounted) return;
    final appearance = store.restoreSnapshot(data);
    status = tr.restored(info.customers, info.orders, info.photos);
    try {
      await widget.restoreAppearance(appearance);
    } catch (_) {
      status = '$status ${tr.appearanceNotRestored}';
    }
  }

  static List<(String, String)> _contentRows(
    Tr tr, {
    required int customers,
    required int measurements,
    required int orders,
    required int photos,
  }) => [
    (tr.incCustomers, tr.n(customers)),
    (tr.measurementSets, tr.n(measurements)),
    (tr.orders, tr.n(orders)),
    (tr.incPhotos, tr.n(photos)),
  ];

  static String _saving(Tr tr, int original, int packed) {
    if (original <= 0 || packed >= original) return tr.alreadyCompact;
    return tr.smaller((100 - packed * 100 / original).round());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tr = Tr.of(context);
    final contents = ref
        .watch(customerStoreProvider)
        .whenOrNull(
          data: (store) {
            try {
              return store.contents;
            } on Exception {
              return null;
            }
          },
        );
    VoidCallback? run(_Operation operation) =>
        busy ? null : () => transfer(operation);
    return SectionPanel(
      title: tr.backupTitle,
      icon: Icons.shield_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          _LastBackupBanner(lastBackup: lastBackup),
          Text(tr.included, style: theme.textTheme.labelLarge),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Included(Icons.badge_outlined, tr.incCustomers, contents?.customers),
              _Included(
                Icons.straighten_outlined,
                tr.incMeasurements,
                contents?.measurements,
              ),
              _Included(
                Icons.receipt_long_outlined,
                tr.incOrders,
                contents?.orders,
              ),
              _Included(
                Icons.photo_library_outlined,
                tr.incPhotos,
                contents?.photos,
              ),
              _Included(Icons.palette_outlined, tr.incSettings, null),
            ],
          ),
          Text(
            tr.backupExplain,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          _BackupAction(
            icon: Icons.backup_outlined,
            title: tr.backupNow,
            subtitle: tr.backupNowHint,
            onTap: run(_Operation.create),
          ),
          _BackupAction(
            icon: Icons.settings_backup_restore_rounded,
            title: tr.restore,
            subtitle: tr.restoreHint,
            onTap: run(_Operation.restore),
          ),
          _BackupAction(
            icon: Icons.verified_outlined,
            title: tr.verify,
            subtitle: tr.verifyHint,
            onTap: run(_Operation.verify),
          ),
          if (busy)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                const LinearProgressIndicator(),
                if (stage.isNotEmpty)
                  Semantics(liveRegion: true, child: Text(stage)),
              ],
            ),
          if (status.isNotEmpty) StatusMessage(status, error: failed),
        ],
      ),
    );
  }
}

class _LastBackupBanner extends StatelessWidget {
  const _LastBackupBanner({required this.lastBackup});
  final DateTime? lastBackup;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tr = Tr.of(context);
    final when = lastBackup;
    final stale =
        when == null || DateTime.now().difference(when).inDays >= 7;
    final color = stale ? scheme.error : scheme.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: Design.radius,
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        spacing: 12,
        children: [
          Icon(
            stale ? Icons.history_toggle_off_rounded : Icons.cloud_done_outlined,
            color: color,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  when == null ? tr.noBackupYet : tr.lastBackup(when),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  stale ? tr.backupReminder : tr.backedUp,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Included extends StatelessWidget {
  const _Included(this.icon, this.label, this.count);
  final IconData icon;
  final String label;
  final int? count;

  @override
  Widget build(BuildContext context) => Chip(
    avatar: Icon(icon, size: 18),
    label: Text(
      count == null ? label : '$label · ${Tr.of(context).n(count!)}',
    ),
  );
}

class _BackupAction extends StatelessWidget {
  const _BackupAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerHigh,
    borderRadius: Design.radius,
    child: ListTile(
      enabled: onTap != null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: IconBadge(icon, size: 40),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );
}

/// Label/value summary used after backup, after verify and before restore.
class _SummaryDialog extends StatelessWidget {
  const _SummaryDialog({
    required this.icon,
    required this.title,
    required this.rows,
    required this.confirmLabel,
    this.warning,
    this.cancelLabel,
    this.destructive = false,
  });
  final IconData icon;
  final String title;
  final List<(String, String)> rows;
  final String confirmLabel;
  final String? warning;
  final String? cancelLabel;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      icon: Icon(icon),
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            for (final (label, value) in rows)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            if (warning case final warning?) ...[
              const SizedBox(height: 4),
              StatusMessage(warning),
            ],
          ],
        ),
      ),
      actions: [
        if (cancelLabel case final cancel?)
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancel),
          ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.error,
                  foregroundColor: theme.colorScheme.onError,
                )
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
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
  bool hidden = true;

  bool get creating => widget.operation == _Operation.create;
  bool get valid =>
      password.length >= 10 && (!creating || confirmation == password);

  void submit() {
    if (valid) Navigator.pop(context, password);
  }

  Widget field(Tr tr, String label, ValueChanged<String> update, {bool first = false}) =>
      TextField(
        obscureText: hidden,
        enableSuggestions: false,
        autocorrect: false,
        autofocus: first,
        textDirection: TextDirection.ltr,
        onSubmitted: (_) => submit(),
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.key_rounded),
          suffixIcon: IconButton(
            tooltip: hidden ? tr.showPassword : tr.hidePassword,
            icon: Icon(
              hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            ),
            onPressed: () => setState(() => hidden = !hidden),
          ),
        ),
        onChanged: (value) => setState(() => update(value)),
      );

  @override
  Widget build(BuildContext context) {
    final tr = Tr.of(context);
    return AlertDialog(
      icon: Icon(creating ? Icons.lock_outline_rounded : Icons.lock_open_rounded),
      title: Text(creating ? tr.protectTitle : tr.unlockTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 14,
          children: [
            Text(creating ? tr.protectBody : tr.unlockBody),
            field(tr, tr.password, (value) => password = value, first: true),
            if (creating)
              field(tr, tr.confirmPassword, (value) => confirmation = value),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr.cancel),
        ),
        FilledButton(
          onPressed: valid ? submit : null,
          child: Text(creating ? tr.createBackup : tr.unlock),
        ),
      ],
    );
  }
}
