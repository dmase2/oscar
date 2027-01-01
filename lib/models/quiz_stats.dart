import 'package:flutter/foundation.dart';
import 'package:quiz_core/quiz_core.dart';

import 'quiz.dart';

/// Quiz streaks, counted in calendar days with at least one finished quiz.
@immutable
class QuizStreak {
  const QuizStreak({
    required this.current,
    required this.best,
    required this.playedToday,
  });

  /// Days in a row up to today. A streak that ended yesterday still counts
  /// until today is over, so it doesn't read 0 before the day's first quiz.
  final int current;
  final int best;
  final bool playedToday;
}

QuizStreak quizStreak(List<QuizRun> runs, DateTime now) {
  // Calendar days in UTC, so a daylight-saving change can't break a run.
  int dayNumber(DateTime d) => DateTime.utc(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime.utc(2000)).inDays;

  final played = {for (final r in runs) dayNumber(r.finishedAt)};
  var best = 0;
  var run = 0;
  int? previous;
  for (final day in played.toList()..sort()) {
    run = previous != null && day == previous + 1 ? run + 1 : 1;
    if (run > best) best = run;
    previous = day;
  }

  final today = dayNumber(now);
  var current = 0;
  var day = played.contains(today) ? today : today - 1;
  while (played.contains(day)) {
    current++;
    day--;
  }
  return QuizStreak(
    current: current,
    best: best,
    playedToday: played.contains(today),
  );
}

/// Right answers, hinted or not, out of questions answered.
@immutable
class QuizScore {
  const QuizScore({required this.correct, required this.total});

  factory QuizScore.of(Iterable<QuizRun> runs) => QuizScore(
    correct: runs.fold(0, (n, r) => n + r.correct),
    total: runs.fold(0, (n, r) => n + r.total),
  );

  final int correct;
  final int total;

  /// 0 to 100, or null before any answer.
  int? get percent => total == 0 ? null : (correct * 100 / total).round();
}

/// The score for each kind of quiz played, in [QuizMode] order. The null
/// mode, last, is mixed quizzes and the daily five.
List<({QuizMode? mode, QuizScore score})> scoreByMode(List<QuizRun> runs) => [
  for (final mode in <QuizMode?>[...QuizMode.values, null])
    if (QuizScore.of(runs.where((r) => r.skill == mode?.name)) case final score
        when score.total > 0)
      (mode: mode, score: score),
];

/// Mastery counts for a group of subjects.
@immutable
class GroupMastery {
  const GroupMastery({
    required this.name,
    required this.label,
    required this.counts,
  });

  final String name;
  final String label;

  /// Subjects at each level; the null key counts those never asked.
  final Map<MasteryLevel?, int> counts;

  int get total => counts.values.fold(0, (a, b) => a + b);
  int of(MasteryLevel? level) => counts[level] ?? 0;
}

/// Mastery by award, in [QuizAward] order, then of records. Groups without
/// data are left out.
List<GroupMastery> masteryByGroup(
  List<QuizSubject> subjects,
  MasteryBook book,
) {
  GroupMastery group(
    String name,
    String label,
    Iterable<QuizSubject> members,
  ) => GroupMastery(
    name: name,
    label: label,
    counts: book.countLevels(members.map((s) => s.id)),
  );
  return [
    for (final award in QuizAward.values)
      group(
        award.name,
        award.label,
        subjects.whereType<OscarContest>().where((c) => c.award == award),
      ),
    group('records', 'Records', subjects.whereType<OscarRecord>()),
  ].where((g) => g.total > 0).toList();
}
