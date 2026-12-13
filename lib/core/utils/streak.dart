import '../../models/enums.dart';
import 'dates.dart';

/// Streak numbers (spec §3.4).
class StreakInfo {
  const StreakInfo({
    required this.current,
    required this.longest,
    required this.recordedToday,
    required this.lastNights,
  });

  static const empty = StreakInfo(
    current: 0,
    longest: 0,
    recordedToday: false,
    lastNights: [false, false, false, false, false, false, false],
  );

  /// Consecutive recorded nights ending today or yesterday.
  final int current;

  /// Longest run ever, including imported history.
  final int longest;

  final bool recordedToday;

  /// The last 7 nights, oldest first, ending today.
  final List<bool> lastNights;
}

/// Computes streaks from the dream dates in the journal.
///
/// Imported dreams count toward history and the longest streak, but count
/// toward the current streak only if they are dated today or yesterday, so
/// an import can't fake a habit (spec §3.4).
StreakInfo computeStreak(
  Iterable<({DateTime dreamDate, DreamSource source})> dreams,
  DateTime now,
) {
  final today = dateOnly(now);
  final yesterday = DateTime(today.year, today.month, today.day - 1);

  final all = <DateTime>{};
  final habit = <DateTime>{};
  for (final d in dreams) {
    final night = dateOnly(d.dreamDate);
    all.add(night);
    if (d.source == DreamSource.app || !night.isBefore(yesterday)) {
      habit.add(night);
    }
  }

  var current = 0;
  var cursor = habit.contains(today) ? today : yesterday;
  while (habit.contains(cursor)) {
    current++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }

  var longest = 0;
  var run = 0;
  DateTime? prev;
  for (final night in all.toList()..sort()) {
    run = (prev != null && daysBetween(prev, night) == 1) ? run + 1 : 1;
    if (run > longest) longest = run;
    prev = night;
  }

  return StreakInfo(
    current: current,
    longest: longest < current ? current : longest,
    recordedToday: habit.contains(today),
    lastNights: [
      for (var i = 6; i >= 0; i--)
        all.contains(DateTime(today.year, today.month, today.day - i)),
    ],
  );
}
