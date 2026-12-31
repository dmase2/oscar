import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/objectbox.g.dart';
import 'package:oscars/repositories/objectbox_quiz_store.dart';
import 'package:quiz_core/quiz_core.dart';

/// Needs `lib/libobjectbox.dylib` to match the objectbox package. Fails
/// rather than skips without it, so a stale library can't pass unnoticed.
void main() {
  late Directory dir;
  late Store store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('oscars_quiz_store_test_');
    store = await openStore(directory: dir.path);
  });

  tearDown(() async {
    store.close();
    await dir.delete(recursive: true);
  });

  AnswerEvent event(AnswerOutcome outcome, int day) => AnswerEvent(
    id: AnswerEvent.newId(),
    deck: 'oscars',
    subjectId: 'bestPicture-67',
    skill: 'winner',
    outcome: outcome,
    at: DateTime(2026, 12, day),
  );

  test('answers update one mastery record, kept after reopening', () async {
    final quiz = ObjectBoxQuizStore(store);
    await quiz.recordAnswer(event(AnswerOutcome.correct, 1));
    await quiz.recordAnswer(event(AnswerOutcome.correct, 2));
    await quiz.recordAnswer(event(AnswerOutcome.hinted, 3));
    store.close();
    store = await openStore(directory: dir.path);

    final book = await ObjectBoxQuizStore(store).watchMastery().first;
    expect(book.byId.values, [
      SubjectMastery(
        subjectId: 'bestPicture-67',
        box: 2,
        attempts: 3,
        correct: 3,
        lastSeen: DateTime(2026, 12, 3),
      ),
    ]);
  });

  test('finished quizzes come back oldest first', () async {
    final quiz = ObjectBoxQuizStore(store);
    for (final day in [5, 4]) {
      await quiz.recordRun(
        QuizRun(
          finishedAt: DateTime(2026, 12, day),
          correct: day,
          total: 5,
          daily: true,
        ),
      );
    }
    final runs = await quiz.watchRuns().first;
    expect(runs.map((r) => r.correct), [4, 5]);
    expect(runs.first.daily, isTrue);
  });
}
