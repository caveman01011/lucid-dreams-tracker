import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/data/db/app_database.dart';
import 'package:lucidtracker/data/repositories/dream_repository.dart';
import 'package:lucidtracker/models/dream_entry.dart';

void main() {
  late AppDatabase db;
  late DreamRepository repo;
  var now = DateTime(2026, 12, 14, 6, 40);

  setUp(() {
    now = DateTime(2026, 12, 14, 6, 40);
    db = AppDatabase(NativeDatabase.memory());
    repo = DreamRepository(db, clock: () => now);
  });
  tearDown(() => db.close());

  test('dreamDate defaults to the wake-up date', () async {
    final id = await repo.createDream(body: 'A dream');
    final d = (await repo.getDream(id))!.dream;
    expect(d.dreamDate, DateTime(2026, 12, 14));
  });

  test('journal is newest night first and hides trashed dreams', () async {
    final a = await repo.createDream(
      body: 'older',
      dreamDate: DateTime(2026, 12, 12),
    );
    final b = await repo.createDream(body: 'newer');
    var list = await repo.watchJournal().first;
    expect(list.map((e) => e.id), [b, a]);

    await repo.moveToTrash(b);
    list = await repo.watchJournal().first;
    expect(list.map((e) => e.id), [a]);
    expect((await repo.watchTrash().first).single.id, b);

    await repo.restore(b);
    expect(await repo.watchJournal().first, hasLength(2));
  });

  test('search matches prefixes across title, body and tags', () async {
    final a = await repo.createDream(
      title: 'Flying',
      body: 'over the old school',
    );
    final b = await repo.createDream(body: 'Teeth falling out');
    await repo.setTags(b, ['Nightmare ', 'nightmare', 'teeth']);

    Future<List<String>> search(String q) async =>
        (await repo.watchJournal(DreamFilter(query: q)).first)
            .map((e) => e.id)
            .toList();

    expect(await search('fly'), [a]);
    expect(await search('scho'), [a]);
    expect(await search('nightm'), [b]);
    expect(await search('"); DROP TABLE dreams; --'), isEmpty);
    expect(await search('   '), hasLength(2));
  });

  test('tags are normalized and filterable', () async {
    final id = await repo.createDream(body: 'x');
    await repo.setTags(id, [' Flying', 'flying', 'WATER', '']);
    final e = (await repo.getDream(id))!;
    expect(e.tags, ['flying', 'water']);
    expect(await repo.watchTagNames().first, ['flying', 'water']);
    final filtered = await repo
        .watchJournal(const DreamFilter(tag: 'water'))
        .first;
    expect(filtered.single.id, id);
  });

  test('flag filters', () async {
    final lucid = await repo.createDream(body: 'lucid');
    await repo.updateDream(
      lucid,
      const DreamsCompanion(isLucid: Value(true), isFavorite: Value(true)),
    );
    await repo.createDream(body: 'plain');
    expect(
      (await repo.watchJournal(const DreamFilter(lucidOnly: true)).first)
          .single
          .id,
      lucid,
    );
    expect(
      await repo.watchJournal(const DreamFilter(hasVoiceOnly: true)).first,
      isEmpty,
    );
  });

  test('empty dreams are discarded, others are kept', () async {
    final empty = await repo.createDream();
    expect(await repo.discardIfEmpty(empty), isTrue);
    expect(await repo.getDream(empty), isNull);

    final titled = await repo.createDream(title: 'Only a title');
    expect(await repo.discardIfEmpty(titled), isFalse);
  });

  test('trash is purged after 30 days', () async {
    final id = await repo.createDream(body: 'bye');
    await repo.moveToTrash(id);
    now = now.add(const Duration(days: 29));
    expect(await repo.purgeExpiredTrash(), 0);
    now = now.add(const Duration(days: 2));
    expect(await repo.purgeExpiredTrash(), 1);
    expect(await repo.getDream(id), isNull);
    expect(await repo.searchIds('bye'), isEmpty);
  });

  test('display title falls back to the first line', () async {
    final id = await repo.createDream(body: '\nFirst line\nsecond line');
    final e = (await repo.getDream(id))!;
    expect(e.displayTitle((_) => ''), 'First line');
    expect(e.excerpt(), 'second line');
  });
}
