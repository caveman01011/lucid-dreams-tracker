import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/db/app_database.dart';
import 'export_actions.dart';

/// Settings ▸ Import & export (spec §4.5). Everything lives on this phone,
/// so this is how users keep a copy or move to a new phone.
class ImportExportScreen extends ConsumerWidget {
  const ImportExportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(lastExportProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Import & export')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: const Text('Your dreams are only on this phone'),
            subtitle: Text(
              last == null
                  ? 'You haven’t exported a backup yet.'
                  : 'Last backup: ${DateFormat.yMMMd().add_jm().format(last)}',
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('Import dreams'),
            subtitle: const Text(
              'Dreams JSON, backup ZIP, Google Keep, other JSON',
            ),
            onTap: () => context.push('/settings/import-export/import'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.archive_outlined),
            title: const Text('Full backup (.zip)'),
            subtitle: const Text(
              'All dreams and voice notes. Restore it here or on a new phone.',
            ),
            onTap: () => runExport(
              context,
              ref,
              (s) => s.exportBackupZip(),
              title: 'backup',
              countsAsBackup: true,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.data_object_rounded),
            title: const Text('Export dreams as JSON'),
            subtitle: const Text('Text and details only, no audio'),
            onTap: () => runExport(
              context,
              ref,
              (s) => s.exportJson(),
              title: 'JSON export',
              countsAsBackup: true,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.audio_file_outlined),
            title: const Text('Download voice notes'),
            subtitle: const Text('Every .m4a in one .zip, organized by date'),
            onTap: () => runExport(
              context,
              ref,
              (s) => s.exportVoiceNotesZip(),
              title: 'voice notes',
            ),
          ),
          const Divider(),
          _UndoTile(),
        ],
      ),
    );
  }
}

class _UndoTile extends ConsumerStatefulWidget {
  @override
  ConsumerState<_UndoTile> createState() => _UndoTileState();
}

class _UndoTileState extends ConsumerState<_UndoTile> {
  late Future<ImportBatche?> _batch = ref
      .read(importServiceProvider)
      .undoableBatch();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _batch,
    builder: (context, snap) {
      final batch = snap.data;
      if (batch == null) return const SizedBox.shrink();
      return ListTile(
        leading: const Icon(Icons.undo_rounded),
        title: Text('Undo last import (${batch.itemCount} dreams)'),
        subtitle: Text(
          'Imported ${DateFormat.MMMd().add_jm().format(batch.createdAt)}',
        ),
        onTap: () async {
          await ref.read(importServiceProvider).undo(batch.id);
          setState(
            () => _batch = ref.read(importServiceProvider).undoableBatch(),
          );
        },
      );
    },
  );
}
