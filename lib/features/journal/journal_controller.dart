import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../models/dream_entry.dart';

final journalFilterProvider =
    NotifierProvider<JournalFilterController, DreamFilter>(
      JournalFilterController.new,
    );

class JournalFilterController extends Notifier<DreamFilter> {
  @override
  DreamFilter build() => const DreamFilter();

  void update(DreamFilter Function(DreamFilter) change) =>
      state = change(state);

  void clear() => state = const DreamFilter();
}

final journalProvider = StreamProvider<List<DreamEntry>>((ref) {
  final filter = ref.watch(journalFilterProvider);
  return ref.watch(dreamRepositoryProvider).watchJournal(filter);
});

/// Unfiltered counts for the header ("84 nights").
final journalStatsProvider = StreamProvider<({int dreams, int nights})>((ref) {
  return ref.watch(dreamRepositoryProvider).watchJournal().map((all) {
    final nights = all.map((e) => e.dream.dreamDate).toSet().length;
    return (dreams: all.length, nights: nights);
  });
});

final tagNamesProvider = StreamProvider<List<String>>(
  (ref) => ref.watch(dreamRepositoryProvider).watchTagNames(),
);

final dreamProvider = StreamProvider.family<DreamEntry?, String>(
  (ref, id) => ref.watch(dreamRepositoryProvider).watchDream(id),
);

final trashProvider = StreamProvider<List<DreamEntry>>(
  (ref) => ref.watch(dreamRepositoryProvider).watchTrash(),
);
