import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/models/quiz.dart';
import 'package:oscars/services/build_oscar_winner.dart';
import 'package:oscars/services/quiz_engine.dart';
import 'package:quiz_core/quiz_core.dart';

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

  test('every question from the real data is sound', () {
    expect(engine.contests.length, greaterThan(600));
    expect(
      engine.contests.map((c) => c.id).toSet(),
      hasLength(engine.contests.length),
    );
    for (final mode in QuizMode.values) {
      if (mode == QuizMode.record) continue;
      var asked = 0;
      for (var seed = 0; seed < 3; seed++) {
        final random = Random(seed);
        for (final contest in engine.contests) {
          final q = engine.question(mode, contest, random);
          if (q == null) continue;
          asked++;
          expect(q.subjectId, contest.id);
          expect(q.options.map((o) => o.label).toSet(), hasLength(4));
          expect(q.options.every((o) => o.label.trim().isNotEmpty), isTrue);
          expect(q.options.where((o) => q.isCorrect(o.id)), hasLength(1));
          final right = q.options.firstWhere((o) => q.isCorrect(o.id));
          expect(q.explanation, contains(right.label));
          expect(q.hint ?? '', isNot(contains(right.label)));
        }
      }
      expect(asked, greaterThan(1000), reason: mode.name);
    }
  });

  test('a tied winner is never a wrong option', () {
    // 41st ceremony: Katharine Hepburn and Barbra Streisand tied.
    final tie = engine.byId('bestActress-41')! as OscarContest;
    const winners = {'Katharine Hepburn', 'Barbra Streisand'};
    expect(tie.winnerNames, winners);
    final answers = <String>{};
    for (var seed = 0; seed < 30; seed++) {
      final q = engine.question(QuizMode.winner, tie, Random(seed))!;
      expect(q.options.map((o) => o.label).where(winners.contains), [
        q.answerId,
      ]);
      expect(q.explanation, contains('tied with'));
      answers.add(q.answerId);
    }
    expect(answers, winners);
  });

  test('asks nothing with fewer than three losing nominees', () {
    // Best Picture had only two at the 1st ceremony.
    final first = engine.byId('bestPicture-1')! as OscarContest;
    expect(engine.question(QuizMode.winner, first, Random(1)), isNull);
    expect(
      engine.poolFor(const QuizSetup(mode: QuizMode.winner)),
      isNot(contains(first)),
    );
  });

  test('film awards are never asked which film', () {
    expect(
      engine.poolFor(
        const QuizSetup(mode: QuizMode.film, topic: QuizTopic.films),
      ),
      isEmpty,
    );
  });

  test('a setup filters by mode, topic and decade', () {
    const setup = QuizSetup(
      mode: QuizMode.winner,
      topic: QuizTopic.directing,
      decade: 1990,
      length: 20,
    );
    final questions = engine.build(setup, random: Random(1));
    expect(questions, hasLength(10));
    for (final q in questions) {
      expect(q.skill, 'winner');
      final contest = engine.byId(q.subjectId)! as OscarContest;
      expect(contest.award, QuizAward.director);
      expect(contest.decade, 1990);
    }
  });

  test('the daily five holds still all day and favors what was missed', () {
    final date = DateTime(2026, 12, 31);
    List<String> daily(MasteryBook mastery, DateTime at) => [
      for (final q in engine.dailyFive(mastery: mastery, date: at)) q.subjectId,
    ];
    final first = daily(MasteryBook.empty, date);
    expect(first.toSet(), hasLength(dailyLength));
    expect(daily(MasteryBook.empty, DateTime(2026, 12, 31, 23)), first);
    for (final id in first) {
      final contest = engine.byId(id)! as OscarContest;
      expect(QuizEngine.dailyAwards, contains(contest.award));
      expect(contest.year, greaterThanOrEqualTo(QuizEngine.dailyFromYear));
    }

    // Everything mastered today but one: that one is asked first.
    final book = MasteryBook([
      for (final c in engine.contests)
        if (c.id != 'bestPicture-70')
          SubjectMastery(
            subjectId: c.id,
            box: SubjectMastery.maxBox,
            lastSeen: date,
          ),
    ]);
    expect(daily(book, date).first, 'bestPicture-70');
  });

  test('no data gives no questions', () {
    final empty = QuizEngine([]);
    expect(empty.build(const QuizSetup(), random: Random(1)), isEmpty);
    expect(
      empty.dailyFive(mastery: MasteryBook.empty, date: DateTime(2026)),
      isEmpty,
    );
  });
}
