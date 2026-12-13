import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/core/utils/streak.dart';
import 'package:lucidtracker/models/enums.dart';

({DateTime dreamDate, DreamSource source}) app(int y, int m, int d) =>
    (dreamDate: DateTime(y, m, d), source: DreamSource.app);
({DateTime dreamDate, DreamSource source}) imported(int y, int m, int d) =>
    (dreamDate: DateTime(y, m, d), source: DreamSource.importKeep);

void main() {
  final now = DateTime(2026, 12, 14, 7);

  test('no dreams, no streak', () {
    final s = computeStreak([], now);
    expect(s.current, 0);
    expect(s.longest, 0);
    expect(s.recordedToday, isFalse);
  });

  test('streak ending today', () {
    final s = computeStreak([
      app(2026, 12, 14),
      app(2026, 12, 13),
      app(2026, 12, 12),
      app(2026, 12, 10),
    ], now);
    expect(s.current, 3);
    expect(s.recordedToday, isTrue);
    expect(s.lastNights, [false, false, true, false, true, true, true]);
  });

  test('streak ending yesterday is still alive', () {
    final s = computeStreak([app(2026, 12, 13), app(2026, 12, 12)], now);
    expect(s.current, 2);
    expect(s.recordedToday, isFalse);
  });

  test('missing today and yesterday resets to zero', () {
    final s = computeStreak([app(2026, 12, 12), app(2026, 12, 11)], now);
    expect(s.current, 0);
    expect(s.longest, 2);
  });

  test('imports count for history but not the current habit', () {
    final s = computeStreak([
      app(2026, 12, 14),
      imported(2026, 12, 13),
      imported(2026, 12, 12),
      imported(2026, 12, 11),
    ], now);
    // Yesterday's import counts (spec §3.4), older imports don't.
    expect(s.current, 2);
    expect(s.longest, 4);
  });

  test('crosses month and DST boundaries', () {
    final s = computeStreak([
      app(2026, 3, 30),
      app(2026, 3, 29),
      app(2026, 3, 28),
    ], DateTime(2026, 3, 30, 8));
    expect(s.current, 3);
  });
}
