import '../data/db/app_database.dart';

/// A dream with the bits the journal list and detail screens need.
class DreamEntry {
  const DreamEntry({
    required this.dream,
    this.tags = const [],
    this.recordings = const [],
  });

  final Dream dream;
  final List<String> tags;
  final List<Recording> recordings;

  String get id => dream.id;
  bool get hasVoice => recordings.isNotEmpty;
  int get voiceDurationMs => recordings.fold(0, (sum, r) => sum + r.durationMs);

  /// Spec §3.1: title, else first line of the text, else "Voice dream · 6:42 AM".
  String displayTitle(String Function(DateTime) formatTime) {
    final t = dream.title?.trim();
    if (t != null && t.isNotEmpty) return t;
    final firstLine = dream.body
        .split('\n')
        .map((l) => l.trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => '');
    if (firstLine.isNotEmpty) return firstLine;
    if (hasVoice) return 'Voice dream · ${formatTime(dream.createdAt)}';
    return 'Untitled dream';
  }

  /// Body without the line already used as the title.
  String excerpt() {
    final body = dream.body.trim();
    final t = dream.title?.trim();
    if (t != null && t.isNotEmpty) return body;
    final lines = body.split('\n');
    return lines.skip(1).join('\n').trim();
  }
}

/// Journal filters (spec §4.2).
class DreamFilter {
  const DreamFilter({
    this.query = '',
    this.lucidOnly = false,
    this.favoritesOnly = false,
    this.nightmaresOnly = false,
    this.hasVoiceOnly = false,
    this.tag,
  });

  final String query;
  final bool lucidOnly;
  final bool favoritesOnly;
  final bool nightmaresOnly;
  final bool hasVoiceOnly;
  final String? tag;

  bool get isEmpty =>
      query.trim().isEmpty &&
      !lucidOnly &&
      !favoritesOnly &&
      !nightmaresOnly &&
      !hasVoiceOnly &&
      tag == null;

  DreamFilter copyWith({
    String? query,
    bool? lucidOnly,
    bool? favoritesOnly,
    bool? nightmaresOnly,
    bool? hasVoiceOnly,
    String? Function()? tag,
  }) => DreamFilter(
    query: query ?? this.query,
    lucidOnly: lucidOnly ?? this.lucidOnly,
    favoritesOnly: favoritesOnly ?? this.favoritesOnly,
    nightmaresOnly: nightmaresOnly ?? this.nightmaresOnly,
    hasVoiceOnly: hasVoiceOnly ?? this.hasVoiceOnly,
    tag: tag != null ? tag() : this.tag,
  );
}
