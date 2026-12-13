import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/theme/dream_colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/formatting.dart';
import '../../models/dream_entry.dart';
import 'journal_controller.dart';
import 'widgets/backup_nudge.dart';
import 'widgets/dream_card.dart';

/// Journal home (spec §4.2, design system §7.1).
class JournalScreen extends ConsumerWidget {
  const JournalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journal = ref.watch(journalProvider);
    final filter = ref.watch(journalFilterProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _Header(now: now),
          const SliverToBoxAdapter(child: _SearchAndFilters()),
          const SliverToBoxAdapter(child: BackupNudge()),
          ...journal.when(
            data: (entries) => entries.isEmpty
                ? [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: filter.isEmpty
                          ? const _EmptyJournal()
                          : const _NoResults(),
                    ),
                  ]
                : _groupedList(context, ref, entries, now),
            loading: () => const [
              SliverFillRemaining(
                child: Center(child: CircularProgressIndicator.adaptive()),
              ),
            ],
            error: (e, _) => [
              SliverFillRemaining(
                child: Center(child: Text('Could not load dreams: $e')),
              ),
            ],
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 96)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'record',
        onPressed: () => context.push('/capture?mode=voice&autostart=1'),
        icon: const Icon(Icons.mic_rounded),
        label: const Text('Record'),
        tooltip: 'Record a dream',
      ),
    );
  }

  List<Widget> _groupedList(
    BuildContext context,
    WidgetRef ref,
    List<DreamEntry> entries,
    DateTime now,
  ) {
    final groups = <DateTime, List<DreamEntry>>{};
    for (final e in entries) {
      groups.putIfAbsent(e.dream.dreamDate, () => []).add(e);
    }
    return [
      for (final g in groups.entries) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.lg,
              Space.xl,
              Space.lg,
              Space.sm,
            ),
            child: Semantics(
              header: true,
              child: Text(
                nightLabel(g.key, now).toUpperCase(),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Space.lg),
          sliver: SliverList.separated(
            itemCount: g.value.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final entry = g.value[i];
              return Dismissible(
                key: ValueKey(entry.id),
                direction: DismissDirection.endToStart,
                background: _DeleteBackground(),
                onDismissed: (_) => trashWithUndo(context, ref, entry.id),
                child: DreamCard(
                  entry: entry,
                  onTap: () => context.push('/dream/${entry.id}'),
                ),
              );
            },
          ),
        ),
      ],
    ];
  }
}

/// Moves a dream to Recently deleted and offers Undo.
Future<void> trashWithUndo(
  BuildContext context,
  WidgetRef ref,
  String id,
) async {
  final repo = ref.read(dreamRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  await repo.moveToTrash(id);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Text('Moved to Recently deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => repo.restore(id),
        ),
      ),
    );
}

class _Header extends ConsumerWidget {
  const _Header({required this.now});
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dream = context.dream;
    final text = Theme.of(context).textTheme;
    final stats = ref.watch(journalStatsProvider).value;
    final nights = stats?.nights ?? 0;
    // Text on the sky gradient stays light in every theme.
    const onSky = Color(0xFFF2EAF5);
    // Grow the sky with the user's text size so the greeting never clips.
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return SliverAppBar(
      pinned: true,
      expandedHeight: 220 + (textScale - 1).clamp(0, 2) * 90,
      backgroundColor: Theme.of(context).colorScheme.surface,
      actions: [
        IconButton(
          tooltip: 'Write a dream',
          icon: const Icon(Icons.edit_note_rounded),
          onPressed: () => context.push('/capture?mode=text'),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        titlePadding: const EdgeInsetsDirectional.only(
          start: Space.lg,
          bottom: Space.lg,
        ),
        title: Text(
          'Journal',
          style: text.headlineSmall?.copyWith(color: onSky),
        ),
        background: DecoratedBox(
          decoration: BoxDecoration(gradient: dream.sky),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.lg,
                Space.xl,
                Space.lg,
                64,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    greeting(now),
                    style: dream.accent.copyWith(color: onSky, fontSize: 28),
                  ),
                  Semantics(
                    label: '$nights nights recorded',
                    excludeSemantics: true,
                    child: Text(
                      nights == 1 ? '1 night' : '$nights nights',
                      style: text.displaySmall?.copyWith(color: onSky),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchAndFilters extends ConsumerStatefulWidget {
  const _SearchAndFilters();

  @override
  ConsumerState<_SearchAndFilters> createState() => _SearchAndFiltersState();
}

class _SearchAndFiltersState extends ConsumerState<_SearchAndFilters> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(journalFilterProvider);
    final ctrl = ref.read(journalFilterProvider.notifier);
    ref.listen(journalFilterProvider, (_, next) {
      if (next.query.isEmpty && _search.text.isNotEmpty) _search.clear();
    });
    final tags = ref.watch(tagNamesProvider).value ?? const <String>[];

    Widget chip(String label, bool selected, DreamFilter Function(bool) on) =>
        Padding(
          padding: const EdgeInsets.only(right: Space.sm),
          child: FilterChip(
            label: Text(label),
            selected: selected,
            onSelected: (v) => ctrl.update((_) => on(v)),
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(top: Space.lg),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.lg),
            child: SearchBar(
              controller: _search,
              hintText: 'Search dreams',
              leading: const Icon(Icons.search_rounded),
              trailing: [
                if (filter.query.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _search.clear();
                      ctrl.update((f) => f.copyWith(query: ''));
                    },
                  ),
              ],
              onChanged: (q) => ctrl.update((f) => f.copyWith(query: q)),
            ),
          ),
          const SizedBox(height: Space.md),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Space.lg),
            child: Row(
              children: [
                chip(
                  '✦ Lucid',
                  filter.lucidOnly,
                  (v) => filter.copyWith(lucidOnly: v),
                ),
                chip(
                  'Favorites',
                  filter.favoritesOnly,
                  (v) => filter.copyWith(favoritesOnly: v),
                ),
                chip(
                  'Nightmares',
                  filter.nightmaresOnly,
                  (v) => filter.copyWith(nightmaresOnly: v),
                ),
                chip(
                  'Has voice',
                  filter.hasVoiceOnly,
                  (v) => filter.copyWith(hasVoiceOnly: v),
                ),
                if (tags.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: Space.sm),
                    child: MenuAnchor(
                      builder: (context, menu, _) => FilterChip(
                        label: Text(filter.tag ?? 'Tag'),
                        avatar: const Icon(Icons.sell_outlined, size: 18),
                        selected: filter.tag != null,
                        onSelected: (_) {
                          if (filter.tag != null) {
                            ctrl.update((f) => f.copyWith(tag: () => null));
                          } else {
                            menu.isOpen ? menu.close() : menu.open();
                          }
                        },
                      ),
                      menuChildren: [
                        for (final t in tags)
                          MenuItemButton(
                            onPressed: () =>
                                ctrl.update((f) => f.copyWith(tag: () => t)),
                            child: Text(t),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.only(right: Space.xl),
          child: Icon(Icons.delete_outline_rounded, color: cs.onErrorContainer),
        ),
      ),
    );
  }
}

class _EmptyJournal extends StatelessWidget {
  const _EmptyJournal();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(Space.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.bedtime_outlined, size: 56, color: cs.primary),
          const SizedBox(height: Space.lg),
          Text(
            'Your first dream goes here',
            style: text.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Space.sm),
          Text(
            'Record or write it as soon as you wake up. Every night you record trains your dream memory.',
            style: text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Space.xl),
          FilledButton.tonalIcon(
            onPressed: () => context.push('/capture?mode=text'),
            icon: const Icon(Icons.edit_note_rounded),
            label: const Text('Write a dream'),
          ),
        ],
      ),
    );
  }
}

class _NoResults extends ConsumerWidget {
  const _NoResults();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.all(Space.xl),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('No dreams match', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: Space.sm),
        TextButton(
          onPressed: () => ref.read(journalFilterProvider.notifier).clear(),
          child: const Text('Clear filters'),
        ),
      ],
    ),
  );
}
