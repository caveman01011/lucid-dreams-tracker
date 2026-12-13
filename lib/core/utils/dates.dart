/// Date helpers for the dream rules in spec §3.1 and §3.4.
library;

/// Local midnight of [t]. A dream's `dreamDate` is the wake-up date, so a
/// dream recorded at 06:40 on 14 March is stored as 14 March.
DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

/// Default dreamDate for a dream captured at [now].
DateTime defaultDreamDate(DateTime now) => dateOnly(now);

/// Whole calendar days from [from] to [to], safe across DST changes.
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}
