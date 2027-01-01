import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/models/quiz.dart';
import 'package:oscars/models/quiz_stats.dart';
import 'package:quiz_core/quiz_core.dart';

QuizRun run(DateTime at, {int correct = 3, int total = 5, String? skill}) =>
    QuizRun(finishedAt: at, correct: correct, total: total, skill: skill);

void main() {
  final now = DateTime(2026, 12, 31, 20);

  (int, int, bool) streak(List<DateTime> days) {
    final s = quizStreak([for (final d in days) run(d)], now);
    return (s.current, s.best, s.playedToday);
  }

  test('no quizzes, no streak', () => expect(streak([]), (0, 0, false)));

  test('several quizzes a day count once', () {
    expect(
      streak([
        DateTime(2026, 12, 30, 9),
        DateTime(2026, 12, 30, 22),
        DateTime(2026, 12, 31, 7),
      ]),
      (2, 2, true),
    );
  });

  test('a streak that ended yesterday still counts, across a month end', () {
    final s = quizStreak([
      run(DateTime(2026, 11, 30)),
      run(DateTime(2026, 12)),
    ], DateTime(2026, 12, 2, 8));
    expect((s.current, s.playedToday), (2, false));
  });

  test('a gap ends the streak but the best is kept', () {
    expect(
      streak([
        for (var d = 1; d <= 4; d++) DateTime(2026, 12, d),
        DateTime(2026, 12, 31),
      ]),
      (1, 4, true),
    );
    expect(streak([DateTime(2026, 12, 29)]), (0, 1, false));
  });

  test('scores add up by kind, mixed last, unplayed left out', () {
    expect(QuizScore.of(const []).percent, isNull);
    final scores = scoreByMode([
      run(now, correct: 2),
      run(now, correct: 5, skill: 'winner'),
      run(now, correct: 0, skill: 'winner'),
    ]);
    expect(scores.map((s) => (s.mode, s.score.correct, s.score.total)), [
      (QuizMode.winner, 5, 10),
      (null, 2, 5),
    ]);
  });
}
