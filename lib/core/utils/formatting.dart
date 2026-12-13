import 'package:intl/intl.dart';

import 'dates.dart';

/// "Last night", "Yesterday", "Friday, 12 December", "12 December 2025".
String nightLabel(DateTime dreamDate, DateTime now) {
  final diff = daysBetween(dreamDate, now);
  if (diff == 0) return 'Last night';
  if (diff == 1) return 'Yesterday';
  if (diff > 1 && diff < 7) return DateFormat('EEEE').format(dreamDate);
  if (dreamDate.year == now.year) {
    return DateFormat('EEEE, d MMMM').format(dreamDate);
  }
  return DateFormat('d MMMM y').format(dreamDate);
}

/// VHS-style stamp: "DEC 14 · 06:40".
String vhsStamp(DateTime t) =>
    '${DateFormat('MMM d').format(t).toUpperCase()} · ${DateFormat('HH:mm').format(t)}';

String timeOfDay(DateTime t) => DateFormat.jm().format(t);

/// 83000 → "1:23".
String formatDuration(int ms) {
  final d = Duration(milliseconds: ms);
  final m = d.inMinutes;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// Time-of-day greeting for the accent line.
String greeting(DateTime now) {
  final h = now.hour;
  if (h < 5) return 'still dreaming?';
  if (h < 12) return 'good morning, dreamer';
  if (h < 18) return 'good afternoon, dreamer';
  return 'sweet dreams tonight';
}

/// "0 B", "512 KB", "3.4 MB", "1.2 GB".
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB'];
  var v = bytes / 1024;
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  final digits = v < 10 && i > 0 ? 1 : 0;
  return '${v.toStringAsFixed(digits)} ${units[i]}';
}
