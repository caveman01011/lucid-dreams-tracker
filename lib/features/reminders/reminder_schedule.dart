/// Morning reminder schedule (spec §4.7, blueprint §8).
///
/// Instead of one repeating notification, the app keeps one-shot reminders
/// for the next [days] days and reschedules them on every app open and
/// dream save. That way today's reminder can be skipped when a dream was
/// already recorded.
List<DateTime> reminderTimes({
  required int hour,
  required int minute,
  required DateTime now,
  required bool recordedToday,
  int days = 7,
}) {
  final out = <DateTime>[];
  for (var i = 0; i < days + 1 && out.length < days; i++) {
    final t = DateTime(now.year, now.month, now.day + i, hour, minute);
    if (i == 0 && (recordedToday || !t.isAfter(now))) continue;
    out.add(t);
  }
  return out;
}

/// "07:30" → (7, 30). Falls back to 07:30.
(int, int) parseTimeOfDay(String? s) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(s ?? '');
  if (m == null) return (7, 30);
  final h = int.parse(m.group(1)!), min = int.parse(m.group(2)!);
  if (h > 23 || min > 59) return (7, 30);
  return (h, min);
}

String formatTimeOfDay(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
