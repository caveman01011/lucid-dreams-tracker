/// Date parsing for imports (spec §4.4.2): ISO-8601, Unix seconds,
/// milliseconds or microseconds (detected by magnitude). Returns local time.
DateTime? parseFlexibleDate(Object? value) {
  if (value == null) return null;
  if (value is num) return _fromEpoch(value);
  if (value is String) {
    final s = value.trim();
    if (s.isEmpty) return null;
    final n = num.tryParse(s);
    if (n != null) return _fromEpoch(n);
    return DateTime.tryParse(s)?.toLocal();
  }
  return null;
}

DateTime? _fromEpoch(num v) {
  final a = v.abs();
  if (a == 0) return null;
  final int micros;
  if (a < 1e11) {
    micros = (v * 1e6).round(); // seconds
  } else if (a < 1e14) {
    micros = (v * 1e3).round(); // milliseconds
  } else {
    micros = v.round(); // microseconds
  }
  return DateTime.fromMicrosecondsSinceEpoch(micros);
}

DateTime localDate(DateTime t) => DateTime(t.year, t.month, t.day);

/// `2026-12-13` → local midnight.
DateTime? parseDateOnly(Object? value) {
  if (value is! String) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
  if (m == null) {
    final d = parseFlexibleDate(value);
    return d == null ? null : localDate(d);
  }
  return DateTime(
    int.parse(m.group(1)!),
    int.parse(m.group(2)!),
    int.parse(m.group(3)!),
  );
}
