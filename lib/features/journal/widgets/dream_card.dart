import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dream_colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatting.dart';
import '../../../models/dream_entry.dart';

/// DreamCard (design system §6.2): date stamp, title, excerpt, then a footer
/// with flags, tags and voice meta.
class DreamCard extends StatelessWidget {
  const DreamCard({super.key, required this.entry, this.onTap});

  final DreamEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final text = theme.textTheme;
    final dream = context.dream;
    final d = entry.dream;
    final excerpt = entry.excerpt();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    vhsStamp(d.createdAt),
                    style: text.labelMedium?.copyWith(
                      color: cs.tertiary,
                      shadows: [
                        Shadow(
                          color: cs.tertiary.withValues(alpha: 0.5),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (d.isFavorite)
                    Icon(
                      Icons.star_rounded,
                      size: Sizes.iconSm + 2,
                      color: cs.secondary,
                      semanticLabel: 'Favorite',
                    ),
                ],
              ),
              const SizedBox(height: Space.sm),
              Hero(
                tag: 'dream-title-${d.id}',
                child: Material(
                  type: MaterialType.transparency,
                  child: Text(
                    entry.displayTitle(timeOfDay),
                    style: text.headlineSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (excerpt.isNotEmpty) ...[
                const SizedBox(height: Space.xs),
                Text(
                  excerpt,
                  style: text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (_hasFooter) ...[
                const SizedBox(height: Space.md),
                Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (d.isLucid) const LucidBadge(),
                    if (d.isNightmare)
                      TagPill(label: 'nightmare', color: dream.tagNightmare),
                    if (d.isRecurring)
                      TagPill(label: 'recurring', color: dream.tagRecurring),
                    for (final t in entry.tags.take(4))
                      TagPill(label: t, color: dream.tagFragment),
                    if (entry.hasVoice)
                      _Meta(
                        icon: Icons.mic_rounded,
                        label: entry.recordings.length > 1
                            ? '${entry.recordings.length} · ${formatDuration(entry.voiceDurationMs)}'
                            : formatDuration(entry.voiceDurationMs),
                        semantics:
                            '${entry.recordings.length} voice notes, ${formatDuration(entry.voiceDurationMs)}',
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  bool get _hasFooter {
    final d = entry.dream;
    return d.isLucid ||
        d.isNightmare ||
        d.isRecurring ||
        entry.tags.isNotEmpty ||
        entry.hasVoice;
  }
}

/// Tag chip look: colour at 16% alpha as fill, full colour as label (§2.3).
class TagPill extends StatelessWidget {
  const TagPill({super.key, required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(Radii.sm),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 3),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: color, fontSize: 12),
      ),
    ),
  );
}

/// The rainbow marks a lucid dream, and nothing else. The ✦ glyph keeps it
/// readable without colour (§9).
class LucidBadge extends StatelessWidget {
  const LucidBadge({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Lucid dream',
    excludeSemantics: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: context.dream.rainbow,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 3),
        child: Text(
          '✦ lucid',
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: const Color(0xFF2A1A5E), fontSize: 12),
        ),
      ),
    ),
  );
}

class _Meta extends StatelessWidget {
  const _Meta({
    required this.icon,
    required this.label,
    required this.semantics,
  });
  final IconData icon;
  final String label;
  final String semantics;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      label: semantics,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: Sizes.iconSm, color: cs.onSurfaceVariant),
          const SizedBox(width: Space.xs),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
