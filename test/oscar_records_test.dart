import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/models/quiz.dart';
import 'package:oscars/services/build_oscar_winner.dart';
import 'package:oscars/services/quiz_engine.dart';

void main() {
  late QuizEngine engine;

  setUpAll(() async {
    engine = QuizEngine(
      await OscarWinnerFromNomineeCsvService.loadOscarWinnersFromCsvString(
        await File('assets/data/oscar_nominee.csv').readAsString(),
        saveNominees: false,
      ),
    );
  });

  OscarRecord? find(RecordScope scope, RecordMeasure measure, String name) =>
      engine.records
          .where(
            (r) =>
                r.scope == scope &&
                r.measure == measure &&
                r.holder.name == name,
          )
          .firstOrNull;

  test('totals match the published ones', () {
    const noms = RecordMeasure.nominations;
    const wins = RecordMeasure.wins;
    for (final (scope, measure, name, count) in [
      // 60 in the data, one marked as not an official nomination.
      (RecordScope.overall, noms, 'Walt Disney', 59),
      (RecordScope.overall, wins, 'Walt Disney', 22),
      (RecordScope.overall, noms, 'John Williams', 54),
      // Mostly shared with others.
      (RecordScope.overall, noms, 'Edith Head', 35),
      (RecordScope.overall, wins, 'Edith Head', 8),
      (RecordScope.acting, noms, 'Meryl Streep', 21),
      (RecordScope.acting, wins, 'Katharine Hepburn', 4),
      (RecordScope.bestActor, wins, 'Daniel Day-Lewis', 3),
      // 11 in the data, with an unofficial write-in.
      (RecordScope.bestActress, noms, 'Bette Davis', 10),
      (RecordScope.supportingActor, wins, 'Walter Brennan', 3),
      (RecordScope.director, noms, 'William Wyler', 12),
      (RecordScope.director, wins, 'John Ford', 4),
    ]) {
      expect(find(scope, measure, name)?.holder.count, count, reason: name);
    }
  });

  test('only a sole leader holds the record', () {
    OscarRecord record(RecordScope s, RecordMeasure m, String name) =>
        find(s, m, name)!;
    const noms = RecordMeasure.nominations;
    expect(
      record(RecordScope.overall, noms, 'Walt Disney').holdsRecord,
      isTrue,
    );
    expect(
      record(RecordScope.overall, noms, 'John Williams').holdsRecord,
      isFalse,
    );
    // Tied on nine.
    for (final name in ['Spencer Tracy', 'Laurence Olivier']) {
      expect(record(RecordScope.bestActor, noms, name).holdsRecord, isFalse);
    }
  });

  test('a total open to doubt is never asked about or offered', () {
    // One win in 1929 for three films, which the data lists as three wins.
    for (final r in engine.records) {
      if (r.measure != RecordMeasure.wins) continue;
      expect(r.holder.name, isNot('Janet Gaynor'));
      expect(r.fewer.map((h) => h.name), isNot(contains('Janet Gaynor')));
    }
  });

  test('every record question has one right answer', () {
    expect(engine.records.length, greaterThan(80));
    expect(
      engine.records.map((r) => r.id).toSet(),
      hasLength(engine.records.length),
    );
    final prompts = <String>{};
    for (var seed = 0; seed < 10; seed++) {
      final random = Random(seed);
      for (final r in engine.records) {
        final q = engine.question(QuizMode.record, r, random)!;
        prompts.add(q.prompt);
        expect(q.subjectId, r.id);
        expect(q.options.map((o) => o.label).toSet(), hasLength(4));
        final right = q.options.singleWhere((o) => q.isCorrect(o.id));
        expect(q.explanation, contains(right.label));
        final counts = {for (final h in r.fewer) h.id: h.count};
        for (final o in q.options) {
          if (o == right || int.tryParse(o.id) != null) continue;
          expect(counts[o.id], lessThan(r.holder.count));
        }
      }
    }
    expect(
      prompts,
      containsAll([
        'Who has received the most Academy Award nominations?',
        'Who has won the most Best Actress awards?',
        'How many Best Director nominations has Martin Scorsese received?',
      ]),
    );
  });

  test('records follow the setup', () {
    Iterable<OscarRecord> pool(QuizSetup s) =>
        engine.poolFor(s).whereType<OscarRecord>();
    const mode = QuizMode.record;
    expect(pool(const QuizSetup()), isNotEmpty);
    expect(
      engine.poolFor(const QuizSetup(mode: mode)),
      everyElement(isA<OscarRecord>()),
    );
    expect(
      pool(
        const QuizSetup(mode: mode, topic: QuizTopic.directing),
      ).map((r) => r.scope).toSet(),
      {RecordScope.director},
    );
    expect(pool(const QuizSetup(decade: 1990)), isEmpty);
    expect(pool(const QuizSetup(mode: mode, topic: QuizTopic.films)), isEmpty);
  });
}
