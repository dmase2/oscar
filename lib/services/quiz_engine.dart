import 'dart:math';

import 'package:quiz_core/quiz_core.dart';

import '../models/oscar_winner.dart';
import '../models/quiz.dart';

/// Writes questions from the nominee records. Pure Dart: the same records
/// and seeded [Random] give the same questions.
///
/// A wrong option is never also a right answer, even when an award was tied
/// or someone was nominated twice in a year. Where the data can't supply
/// three wrong options, as in some early ceremonies, nothing is asked.
class QuizEngine {
  QuizEngine(List<OscarWinner> records) : contests = _contestsFrom(records);

  /// How many options each question offers.
  static const int optionCount = 4;

  /// The daily five asks only about the best known awards of recent decades:
  /// few enough for the ones missed to come round again.
  static const Set<QuizAward> dailyAwards = {
    QuizAward.bestPicture,
    QuizAward.director,
    QuizAward.bestActor,
    QuizAward.bestActress,
  };
  static const int dailyFromYear = 1980;

  /// Every award with a winner, oldest ceremony first.
  final List<OscarContest> contests;

  late final Map<String, OscarContest> _byId = {
    for (final c in contests) c.id: c,
  };

  late final Map<QuizAward, List<OscarContest>> _byAward = {
    for (final award in QuizAward.values)
      award: [
        for (final c in contests)
          if (c.award == award) c,
      ],
  };

  late final List<int> decades = {for (final c in contests) c.decade}.toList()
    ..sort();

  OscarContest? byId(String id) => _byId[id];

  /// The contests [setup] can ask about.
  List<OscarContest> poolFor(QuizSetup setup) => [
    for (final c in contests)
      if ((setup.topic == null || c.award.topic == setup.topic) &&
          (setup.decade == null || c.decade == setup.decade) &&
          (setup.onlyIds == null || setup.onlyIds!.contains(c.id)) &&
          _modesOf(setup).any((mode) => _canAsk(mode, c)))
        c,
  ];

  /// Up to [QuizSetup.length] questions, each about a different contest, so
  /// one can't give away another. Empty when nothing fits the setup.
  List<Question> build(QuizSetup setup, {required Random random}) => buildQuiz(
    subjects: poolFor(setup),
    skills: _modesOf(setup),
    length: setup.length,
    random: random,
    ask: question,
  );

  /// Five questions for [date], about the big awards the player knows least
  /// or has not seen for longest.
  List<Question> dailyFive({
    required MasteryBook mastery,
    required DateTime date,
  }) => buildDailyQuiz(
    subjects: contests.where(
      (c) => dailyAwards.contains(c.award) && c.year >= dailyFromYear,
    ),
    idOf: (c) => c.id,
    skills: QuizMode.values,
    mastery: mastery,
    date: date,
    ask: question,
  );

  /// One question of [mode] about [contest], or null if the data can't
  /// support it.
  Question? question(QuizMode mode, OscarContest contest, Random random) {
    if (!_canAsk(mode, contest)) return null;
    final winner = contest.winners[random.nextInt(contest.winners.length)];
    return switch (mode) {
      QuizMode.winner => _winner(contest, winner, random),
      QuizMode.film => _film(contest, winner, random),
      QuizMode.ceremony => _ceremony(contest, winner, random),
    };
  }

  static List<QuizMode> _modesOf(QuizSetup setup) =>
      setup.mode != null ? [setup.mode!] : QuizMode.values;

  bool _canAsk(QuizMode mode, OscarContest contest) => switch (mode) {
    QuizMode.winner => contest.losingNames.length >= optionCount - 1,
    QuizMode.film =>
      !contest.award.isForFilm && contest.losingFilms.length >= optionCount - 1,
    QuizMode.ceremony => _byAward[contest.award]!.length >= optionCount,
  };

  Question? _winner(OscarContest contest, OscarWinner winner, Random random) {
    final award = contest.award;
    final answer = contest.nameOf(winner);
    return _named(
      QuizMode.winner,
      contest,
      winner,
      random,
      answer: answer,
      wrong: contest.losingNames,
      prompt: award.isForFilm
          ? 'Which film won ${award.label} at the ${contest.ceremonyLabel}?'
          : 'Who won ${award.label} at the ${contest.ceremonyLabel}?',
      hint: award.isForFilm
          ? _startsWith(answer)
          : 'The winning film was ${winner.film.trim()}.',
    );
  }

  Question? _film(OscarContest contest, OscarWinner winner, Random random) {
    final film = winner.film.trim();
    if (film.isEmpty) return null;
    return _named(
      QuizMode.film,
      contest,
      winner,
      random,
      answer: film,
      wrong: contest.losingFilms,
      prompt:
          'For which film did ${contest.nameOf(winner)} win '
          '${contest.award.label} at the ${contest.ceremonyLabel}?',
      hint: _startsWith(film),
    );
  }

  Question? _ceremony(OscarContest contest, OscarWinner winner, Random random) {
    final name = contest.nameOf(winner);
    final award = contest.award;
    // Nearby ceremonies first, but none where the same name won again.
    final wrong = pickWrongAnswers(
      subject: contest,
      candidates: _byAward[award]!,
      count: optionCount - 1,
      random: random,
      idOf: (c) => c.id,
      labelOf: (c) => c.ceremonyLabel,
      tierOf: (c) => (c.ceremony - contest.ceremony).abs() ~/ 5,
      accept: (c) => !c.winnerNames.contains(name),
    );
    if (wrong.length < optionCount - 1) return null;
    return Question(
      skill: QuizMode.ceremony.name,
      subjectId: contest.id,
      prompt: award.isForFilm
          ? 'At which ceremony did $name win ${award.label}?'
          : 'At which ceremony did $name win ${award.label} for '
                '${winner.film.trim()}?',
      hint: 'It honored films of the ${contest.decade}s.',
      explanation: _explain(contest, winner),
      options: [
        for (final c in [
          contest,
          ...wrong,
        ]..sort((a, b) => a.ceremony.compareTo(b.ceremony)))
          QuizOption(id: c.id, label: c.ceremonyLabel),
      ],
    );
  }

  /// A question whose options are names from the contest itself.
  Question? _named(
    QuizMode mode,
    OscarContest contest,
    OscarWinner winner,
    Random random, {
    required String answer,
    required Set<String> wrong,
    required String prompt,
    required String? hint,
  }) {
    final picked = pickWrongAnswers(
      subject: answer,
      candidates: wrong,
      count: optionCount - 1,
      random: random,
      idOf: (name) => name,
      labelOf: (name) => name,
      tierOf: (_) => 0,
    );
    if (picked.length < optionCount - 1) return null;
    return Question(
      skill: mode.name,
      subjectId: contest.id,
      answerId: answer,
      prompt: prompt,
      hint: hint,
      explanation: _explain(contest, winner),
      options: [
        for (final name in [answer, ...picked]..shuffle(random))
          QuizOption(id: name, label: name),
      ],
    );
  }

  /// Null for a title such as “Z”, where it would give the answer away.
  static String? _startsWith(String title) =>
      title.length < 2 ? null : 'The title starts with “${title[0]}”.';

  String _explain(OscarContest contest, OscarWinner winner) {
    final name = contest.nameOf(winner);
    final film = contest.award.isForFilm ? '' : ' for ${winner.film.trim()}';
    final others = contest.winnerNames.difference({name});
    final tie = others.isEmpty ? '' : ', tied with ${others.join(' and ')}';
    return '$name won ${contest.award.label}$film at the '
        '${contest.ceremonyLabel}$tie.';
  }

  static List<OscarContest> _contestsFrom(List<OscarWinner> records) {
    final awards = {for (final a in QuizAward.values) a.canonCategory: a};
    final nominees = <(QuizAward, int), List<OscarWinner>>{};
    for (final r in records) {
      final award = awards[r.canonCategory];
      if (award == null || r.ceremony <= 0) continue;
      if (OscarContest.nameFor(award, r).isEmpty) continue;
      (nominees[(award, r.ceremony)] ??= []).add(r);
    }
    return [
      for (final MapEntry(key: (award, _), value: list) in nominees.entries)
        if (list.any((n) => n.winner))
          OscarContest(award: award, nominees: list),
    ]..sort((a, b) {
      final byCeremony = a.ceremony.compareTo(b.ceremony);
      return byCeremony != 0
          ? byCeremony
          : a.award.index.compareTo(b.award.index);
    });
  }
}
