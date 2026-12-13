import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/formatting.dart';
import '../../data/db/app_database.dart';
import 'player_controller.dart';

/// VoiceNotePlayer (design system §6.2): play button, scrubber, duration,
/// speed (spec §4.2: 1× / 1.5× / 2×), and a menu for the recording.
class VoiceNotePlayer extends ConsumerWidget {
  /// Copies the original .m4a (no re-encoding) and saves or shares it
  /// (spec §4.5.2).
  Future<void> _download(
    BuildContext context,
    WidgetRef ref, {
    required bool share,
  }) async {
    final exporter = ref.read(exportServiceProvider);
    final gateway = ref.read(fileGatewayProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await exporter.exportVoiceNote(recording);
      if (share) {
        await gateway.share(file);
      } else if (await gateway.save(file)) {
        messenger.showSnackBar(
          SnackBar(content: Text('Saved ${file.fileName}')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Couldn’t save: $e')));
    } finally {
      await exporter.cleanUp();
    }
  }

  const VoiceNotePlayer({
    super.key,
    required this.recording,
    required this.index,
    this.onDelete,
  });

  final Recording recording;
  final int index;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final playback = ref.watch(playerProvider);
    final player = ref.read(playerProvider.notifier);
    final rel = recording.relativePath;
    final available = rel != null;
    final isCurrent = playback.recordingId == recording.id;
    final playing = isCurrent && playback.playing;
    final total =
        (isCurrent ? playback.duration : null) ??
        Duration(milliseconds: recording.durationMs);
    final position = isCurrent ? playback.position : Duration.zero;
    final maxMs = total.inMilliseconds <= 0 ? 1 : total.inMilliseconds;

    return Material(
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(Radii.full),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Space.sm,
          Space.xs,
          Space.xs,
          Space.xs,
        ),
        child: Row(
          children: [
            IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: cs.tertiary,
                foregroundColor: cs.onTertiary,
              ),
              tooltip: !available
                  ? 'Audio not included'
                  : playing
                  ? 'Pause voice note ${index + 1}'
                  : 'Play voice note ${index + 1}',
              icon: Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              ),
              onPressed: available
                  ? () => player.toggle(
                      recording.id,
                      ref.read(mediaPathsProvider).resolve(rel),
                    )
                  : null,
            ),
            Expanded(
              child: available
                  ? Slider(
                      value: position.inMilliseconds.clamp(0, maxMs).toDouble(),
                      max: maxMs.toDouble(),
                      semanticFormatterCallback: (v) =>
                          formatDuration(v.round()),
                      onChanged: isCurrent
                          ? (v) =>
                                player.seek(Duration(milliseconds: v.round()))
                          : null,
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.md),
                      child: Text(
                        'Audio not included',
                        style: text.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
            ),
            Text(
              isCurrent && position > Duration.zero
                  ? formatDuration(position.inMilliseconds)
                  : formatDuration(total.inMilliseconds),
              style: text.labelMedium,
            ),
            if (isCurrent)
              TextButton(
                onPressed: player.cycleSpeed,
                child: Text(
                  '${playback.speed == playback.speed.roundToDouble() ? playback.speed.toInt() : playback.speed}×',
                  semanticsLabel: 'Playback speed ${playback.speed}',
                ),
              ),
            MenuAnchor(
              builder: (context, menu, _) => IconButton(
                tooltip: 'Voice note options',
                icon: const Icon(Icons.more_vert_rounded),
                onPressed: () => menu.isOpen ? menu.close() : menu.open(),
              ),
              menuChildren: [
                MenuItemButton(
                  leadingIcon: const Icon(Icons.save_alt_rounded),
                  onPressed: available
                      ? () => _download(context, ref, share: false)
                      : null,
                  child: Text(
                    available ? 'Download .m4a' : 'Audio not included',
                  ),
                ),
                MenuItemButton(
                  leadingIcon: const Icon(Icons.ios_share_rounded),
                  onPressed: available
                      ? () => _download(context, ref, share: true)
                      : null,
                  child: const Text('Share .m4a'),
                ),
                MenuItemButton(
                  leadingIcon: const Icon(Icons.delete_outline_rounded),
                  onPressed: onDelete,
                  child: const Text('Delete voice note'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
