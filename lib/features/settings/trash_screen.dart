import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/formatting.dart';
import '../../data/repositories/dream_repository.dart';
import '../journal/journal_controller.dart';

/// Recently deleted (spec §3.5): dreams stay 30 days, then are purged.
class TrashScreen extends ConsumerWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trash = ref.watch(trashProvider);
    final repo = ref.read(dreamRepositoryProvider);
    final now = ref.watch(clockProvider)();
    final items = trash.value ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recently deleted'),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () async {
                final ok = await showAdaptiveDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Delete all permanently?'),
                    content: Text(
                      '${items.length} dreams and their voice notes will be erased from this device. This can’t be undone.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Delete all'),
                      ),
                    ],
                  ),
                );
                if (ok == true) await repo.emptyTrash();
              },
              child: const Text('Empty'),
            ),
        ],
      ),
      body: trash.isLoading
          ? const Center(child: CircularProgressIndicator.adaptive())
          : items.isEmpty
          ? const Center(child: Text('Nothing here'))
          : ListView.builder(
              itemCount: items.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Deleted dreams are erased for good after 30 days.',
                    ),
                  );
                }
                final e = items[i - 1];
                final left =
                    DreamRepository.trashDays -
                    daysBetween(e.dream.deletedAt!, now);
                return ListTile(
                  title: Text(
                    e.displayTitle(timeOfDay),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${nightLabel(e.dream.dreamDate, now)} · $left days left',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Restore',
                        icon: const Icon(Icons.restore_rounded),
                        onPressed: () => repo.restore(e.id),
                      ),
                      IconButton(
                        tooltip: 'Delete permanently',
                        icon: const Icon(Icons.delete_forever_rounded),
                        onPressed: () => repo.deleteForever(e.id),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
