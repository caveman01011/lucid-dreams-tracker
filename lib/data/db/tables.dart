import 'package:drift/drift.dart';

import '../../models/enums.dart';

/// Schema from the technical blueprint §3.1. Media paths are always relative
/// to the media root (see `MediaPaths`).
class Dreams extends Table {
  TextColumn get id => text()();

  /// Wake-up date of the night, stored as local midnight.
  DateTimeColumn get dreamDate => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get title => text().nullable()();
  TextColumn get body => text().withDefault(const Constant(''))();
  BoolColumn get isLucid => boolean().withDefault(const Constant(false))();
  IntColumn get lucidity => integer().nullable()();
  IntColumn get vividness => integer().nullable()();
  IntColumn get mood => intEnum<Mood>().nullable()();
  BoolColumn get isNightmare => boolean().withDefault(const Constant(false))();
  BoolColumn get isRecurring => boolean().withDefault(const Constant(false))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  TextColumn get source => textEnum<DreamSource>()();
  TextColumn get importRef => text().nullable()();
  TextColumn get importBatchId =>
      text().nullable().references(ImportBatches, #id)();

  /// Soft delete: the dream sits in Recently deleted for 30 days.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Recordings extends Table {
  TextColumn get id => text()();
  TextColumn get dreamId =>
      text().references(Dreams, #id, onDelete: KeyAction.cascade)();

  /// Null when the dream came from a JSON import without audio.
  TextColumn get relativePath => text().nullable()();
  IntColumn get durationMs => integer()();
  IntColumn get sizeBytes => integer()();
  IntColumn get sortIndex => integer()();
  TextColumn get transcript => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Attachments extends Table {
  TextColumn get id => text()();
  TextColumn get dreamId =>
      text().references(Dreams, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => textEnum<AttachmentKind>()();
  TextColumn get relativePath => text()();
  IntColumn get sortIndex => integer()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Tags extends Table {
  TextColumn get id => text()();

  /// Lowercase, trimmed.
  TextColumn get name => text()();
  TextColumn get kind => textEnum<TagKind>()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {name, kind},
  ];
}

class DreamTags extends Table {
  TextColumn get dreamId =>
      text().references(Dreams, #id, onDelete: KeyAction.cascade)();
  TextColumn get tagId =>
      text().references(Tags, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {dreamId, tagId};
}

class ImportBatches extends Table {
  TextColumn get id => text()();
  TextColumn get source => textEnum<DreamSource>()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get itemCount => integer()();
  DateTimeColumn get undoneAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// P1 (spec §3.4): a night checked in with no dream recalled.
class NoRecallCheckins extends Table {
  DateTimeColumn get date => dateTime()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {date};
}

/// Small key/value store: settings, longest streak, last export time.
class AppMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
