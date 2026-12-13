import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/repositories/settings_repository.dart';
import 'export_service.dart';

/// Builds an export file with a progress dialog, then offers Save to device
/// or Share (spec §4.5). Nothing leaves the phone until the user picks one.
Future<void> runExport(
  BuildContext context,
  WidgetRef ref,
  Future<ExportFile?> Function(ExportService) build, {
  required String title,
  bool countsAsBackup = false,
}) async {
  final exporter = ref.read(exportServiceProvider);
  final gateway = ref.read(fileGatewayProvider);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);

  showAdaptiveDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      content: Row(
        children: [
          const CircularProgressIndicator.adaptive(),
          const SizedBox(width: 24),
          Expanded(child: Text('Preparing $title…')),
        ],
      ),
    ),
  );

  ExportFile? file;
  Object? error;
  try {
    file = await build(exporter);
  } catch (e) {
    error = e;
  }
  navigator.pop();
  if (error != null || file == null) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error == null ? 'Nothing to export' : 'Export failed: $error',
        ),
      ),
    );
    return;
  }
  if (!context.mounted) return;

  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(file!.fileName),
            subtitle: const Text('Stays on this phone until you choose.'),
          ),
          ListTile(
            leading: const Icon(Icons.save_alt_rounded),
            title: const Text('Save to device'),
            onTap: () => Navigator.pop(context, 'save'),
          ),
          ListTile(
            leading: const Icon(Icons.ios_share_rounded),
            title: const Text('Share'),
            subtitle: const Text('Drive, email, messages…'),
            onTap: () => Navigator.pop(context, 'share'),
          ),
        ],
      ),
    ),
  );

  try {
    var done = false;
    if (choice == 'save') {
      done = await gateway.save(file);
      if (done) {
        messenger.showSnackBar(
          SnackBar(content: Text('Saved ${file.fileName}')),
        );
      }
    } else if (choice == 'share') {
      await gateway.share(file);
      done = true;
    }
    if (done && countsAsBackup) await exporter.markExported();
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Couldn’t save: $e')));
  } finally {
    await exporter.cleanUp();
  }
}

final lastExportProvider = StreamProvider<DateTime?>(
  (ref) =>
      SettingsRepository(ref.watch(databaseProvider))
          .watch(SettingsKeys.lastExportAt)
          .map((v) => v == null ? null : DateTime.tryParse(v)),
);
