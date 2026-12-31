import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/models/oscar_winner.dart';
import 'package:oscars/models/quiz.dart';
import 'package:oscars/services/build_oscar_winner.dart';
import 'package:oscars/services/quiz_generator.dart';

void main() {
  late List<OscarWinner> records;

  setUpAll(() async {
    records =
        await OscarWinnerFromNomineeCsvService.loadOscarWinnersFromCsvString(
          await File('assets/data/oscar_nominee.csv').readAsString(),
          saveNominees: false,
        );
  });

  List<QuizQuestion> all(
    int seed, {
    List<OscarWinner>? from,
    QuizTopic topic = QuizTopic.mixed,
    int? decade,
  }) => QuizGenerator(
    random: Random(seed),
  ).generate(from ?? records, topic: topic, decade: decade, count: 100000);

  test('every question from the real data is well formed', () {
    for (var seed = 0; seed < 20; seed++) {
      final questions = all(seed);
      expect(questions.length, greaterThan(600));
      expect(
        questions.map((q) => q.prompt).toSet(),
        hasLength(questions.length),
      );
      for (final q in questions) {
        expect(q.options.toSet(), hasLength(4), reason: q.prompt);
        expect(q.options.every((o) => o.trim().isNotEmpty), isTrue);
        expect(q.explanation, contains(q.correctAnswer));
        expect(q.explanation, isNot(matches(RegExp(r'[.?!]\.$'))));
      }
    }
  });

  test('exactly one option is a winner, even when the award was a tie', () {
    // 41st ceremony: Katharine Hepburn and Barbra Streisand tied.
    final tie = records
        .where(
          (r) =>
              r.ceremony == 41 &&
              r.canonCategory == 'ACTRESS IN A LEADING ROLE',
        )
        .toList();
    const winners = {'Katharine Hepburn', 'Barbra Streisand'};
    var checked = 0;
    for (var seed = 0; seed < 50; seed++) {
      for (final q in all(seed, from: tie)) {
        if (!q.prompt.startsWith('Who won')) continue;
        checked++;
        expect(q.options.where(winners.contains), [q.correctAnswer]);
        expect(q.explanation, contains('tied with'));
      }
    }
    expect(checked, greaterThan(0));
  });

  test('skips contests with fewer than three losing nominees', () {
    // Best Picture had only two losing nominees at the 1st ceremony.
    final first = records.where(
      (r) => r.ceremony == 1 && r.canonCategory == 'BEST PICTURE',
    );
    expect(first, isNotEmpty);
    expect(all(1, from: first.toList()), isEmpty);
  });

  test('filters by topic and decade', () {
    final questions = all(1, topic: QuizTopic.directing, decade: 1990);
    expect(questions, hasLength(10));
    expect(questions.map((q) => q.categoryLabel).toSet(), {'Best Director'});
    for (final q in questions) {
      expect(q.prompt, matches(RegExp(r'\(199\d films\)')));
    }
  });

  test('respects count and handles empty data', () {
    final generator = QuizGenerator(random: Random(1));
    expect(generator.generate(records, count: 10), hasLength(10));
    expect(generator.generate([]), isEmpty);
  });
}
