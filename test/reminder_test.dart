import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/features/reminders/reminder_schedule.dart';

void main() {
  test('schedules the next 7 mornings, today included if still ahead', () {
    final t = reminderTimes(
      hour: 7,
      minute: 30,
      now: DateTime(2026, 12, 14, 6),
      recordedToday: false,
    );
    expect(t, hasLength(7));
    expect(t.first, DateTime(2026, 12, 14, 7, 30));
    expect(t.last, DateTime(2026, 12, 20, 7, 30));
  });

  test('skips today when a dream is already recorded', () {
    final t = reminderTimes(
      hour: 7,
      minute: 30,
      now: DateTime(2026, 12, 14, 6),
      recordedToday: true,
    );
    expect(t.first, DateTime(2026, 12, 15, 7, 30));
    expect(t, hasLength(7));
  });

  test('skips today once the time has passed', () {
    final t = reminderTimes(
      hour: 7,
      minute: 30,
      now: DateTime(2026, 12, 14, 9),
      recordedToday: false,
    );
    expect(t.first, DateTime(2026, 12, 15, 7, 30));
  });

  test('time parsing', () {
    expect(parseTimeOfDay('06:05'), (6, 5));
    expect(parseTimeOfDay('99:00'), (7, 30));
    expect(parseTimeOfDay(null), (7, 30));
    expect(formatTimeOfDay(6, 5), '06:05');
  });
}
