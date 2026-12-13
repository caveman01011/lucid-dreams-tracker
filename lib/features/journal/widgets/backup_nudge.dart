import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../import_export/export_actions.dart';
import '../../settings/preferences.dart';
import '../../settings/theme_controller.dart';
import '../journal_controller.dart';

/// Whether to show the backup nudge (spec §4.5.4): never backed up, 30 or
/// more dreams, and not dismissed in the last 30 days.
bool shouldNudgeBackup({
  required int dreams,
  required DateTime? lastExport,
  required DateTime? dismissedAt,
  required DateTime now,
}) =>
    dreams >= 30 &&
    lastExport == null &&
    (dismissedAt == null || now.difference(dismissedAt).inDays >= 30);

final showBackupNudgeProvider = Provider<bool>((ref) {
  final stats = ref.watch(journalStatsProvider).value;
  final lastExport = ref.watch(lastExportProvider);
  final dismissed = ref.watch(settingProvider(SettingsKeys.backupNudgeAt));
  if (stats == null || !lastExport.hasValue || !dismissed.hasValue) {
    return false;
  }
  return shouldNudgeBackup(
    dreams: stats.dreams,
    lastExport: lastExport.value,
    dismissedAt: DateTime.tryParse(dismissed.value ?? ''),
    now: ref.watch(clockProvider)(),
  );
});

class BackupNudge extends ConsumerWidget {
  const BackupNudge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(showBackupNudgeProvider)) return const SizedBox.shrink();
    final count = ref.watch(journalStatsProvider).value?.dreams ?? 0;
    Future<void> dismiss() => ref
        .read(settingsRepositoryProvider)
        .write(
          SettingsKeys.backupNudgeAt,
          ref.read(clockProvider)().toIso8601String(),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.lg, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.lg, Space.lg, Space.sm, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Back up your journal',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: Space.xs),
              Text(
                'You have $count dreams stored only on this phone. '
                'A backup keeps them, voice notes included, if the phone is '
                'lost or replaced.',
              ),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: dismiss, child: const Text('Not now')),
                  TextButton(
                    onPressed: () {
                      dismiss();
                      context.go('/settings/import-export');
                    },
                    child: const Text('Back up'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
