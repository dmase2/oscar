import 'dart:math';

import '../models/oscar_winner.dart';
import '../models/quiz.dart';

/// Builds multiple-choice questions from the nominee records.
///
/// Every wrong option is checked against the data so that it is never also a
/// right answer (ties, and people nominated more than once in the same year).
/// Where the data can't supply three wrong options, as in some early
/// ceremonies, the question is dropped rather than padded.
class QuizGenerator {
  QuizGenerator({Random? random}) : _random = random ?? Random();

  static const optionCount = 4;

  final Random _random;

  static const _categories = <String, _QuizCategory>{
    'ACTOR IN A LEADING ROLE': _QuizCategory('Best Actor', QuizTopic.acting),
    'ACTRESS IN A LEADING ROLE': _QuizCategory(
      'Best Actress',
      QuizTopic.acting,
    ),
    'ACTOR IN A SUPPORTING ROLE': _QuizCategory(
      'Best Supporting Actor',
      QuizTopic.acting,
    ),
    'ACTRESS IN A SUPPORTING ROLE': _QuizCategory(
      'Best Supporting Actress',
      QuizTopic.acting,
    ),
    'DIRECTING': _QuizCategory('Best Director', QuizTopic.directing),
    'BEST PICTURE': _QuizCategory('Best Picture', QuizTopic.films),
    'ANIMATED FEATURE FILM': _QuizCategory(
      'Best Animated Feature',
      QuizTopic.films,
    ),
    'INTERNATIONAL FEATURE FILM': _QuizCategory(
      'Best International Feature',
      QuizTopic.films,
    ),
  };

  /// Returns up to [count] questions, or fewer if the filters don't leave
  /// enough material. [decade] is a start year such as 1990; null means all.
  ///
  /// At most one question is asked per category per ceremony, so that one
  /// question can't give away the answer to another.
  List<QuizQuestion> generate(
    List<OscarWinner> records, {
    QuizTopic topic = QuizTopic.mixed,
    int? decade,
    int count = 10,
  }) {
    final byCategory = <String, Map<int, List<OscarWinner>>>{};
    for (final record in records) {
      final category = _categories[record.canonCategory];
      if (category == null || record.ceremony <= 0) continue;
      if (topic != QuizTopic.mixed && category.topic != topic) continue;
      if (_answerFor(category, record).isEmpty) continue;
      byCategory
          .putIfAbsent(record.canonCategory, () => {})
          .putIfAbsent(record.ceremony, () => [])
          .add(record);
    }

    final contests = <(String, int)>[
      for (final MapEntry(key: category, value: ceremonies)
          in byCategory.entries)
        for (final MapEntry(key: ceremony, value: nominees)
            in ceremonies.entries)
          if (decade == null || nominees.first.yearFilm ~/ 10 * 10 == decade)
            (category, ceremony),
    ]..shuffle(_random);

    final questions = <QuizQuestion>[];
    for (final (category, ceremony) in contests) {
      if (questions.length >= count) break;
      final question = _questionFor(
        _categories[category]!,
        ceremony,
        byCategory[category]!,
      );
      if (question != null) questions.add(question);
    }
    return questions;
  }

  QuizQuestion? _questionFor(
    _QuizCategory category,
    int ceremony,
    Map<int, List<OscarWinner>> ceremonies,
  ) {
    final nominees = ceremonies[ceremony]!;
    final winners = nominees.where((n) => n.winner).toList();
    if (winners.isEmpty) return null;
    final winner = winners[_random.nextInt(winners.length)];

    final builders = [
      () => _whoWon(category, winner, nominees, winners),
      if (category.isFilmAward)
        () => _whichCeremony(category, winner, ceremonies)
      else
        () => _whichFilm(category, winner, nominees, winners),
    ]..shuffle(_random);

    for (final build in builders) {
      final question = build();
      if (question != null) return question;
    }
    return null;
  }

  /// "Who won Best Actor at the 67th Academy Awards?"
  QuizQuestion? _whoWon(
    _QuizCategory category,
    OscarWinner winner,
    List<OscarWinner> nominees,
    List<OscarWinner> winners,
  ) {
    final answer = _answerFor(category, winner);
    final allWinners = winners.map((w) => _answerFor(category, w)).toSet();
    final wrong = nominees
        .map((n) => _answerFor(category, n))
        .toSet()
        .difference(allWinners);
    final event = _ceremonyLabel(winner);
    final others = allWinners.difference({answer});
    final tie = others.isEmpty ? '' : ', tied with ${others.join(' and ')}';
    return _build(
      category: category,
      prompt: category.isFilmAward
          ? 'Which film won ${category.label} at the $event?'
          : 'Who won ${category.label} at the $event?',
      answer: answer,
      wrong: wrong,
      explanation: category.isFilmAward
          ? '$answer won ${category.label} at the $event$tie.'
          : '$answer won ${category.label} for ${winner.film.trim()}$tie.',
    );
  }

  /// "For which film did Tom Hanks win Best Actor at the ...?"
  QuizQuestion? _whichFilm(
    _QuizCategory category,
    OscarWinner winner,
    List<OscarWinner> nominees,
    List<OscarWinner> winners,
  ) {
    final person = _answerFor(category, winner);
    final film = winner.film.trim();
    if (film.isEmpty) return null;
    final event = _ceremonyLabel(winner);
    final winningFilms = winners.map((w) => w.film.trim()).toSet();
    final wrong = nominees
        .map((n) => n.film.trim())
        .where((f) => f.isNotEmpty)
        .toSet()
        .difference(winningFilms);
    return _build(
      category: category,
      prompt: 'For which film did $person win ${category.label} at the $event?',
      answer: film,
      wrong: wrong,
      explanation: '$person won ${category.label} for $film.',
    );
  }

  /// "At which ceremony did Titanic win Best Picture?"
  QuizQuestion? _whichCeremony(
    _QuizCategory category,
    OscarWinner winner,
    Map<int, List<OscarWinner>> ceremonies,
  ) {
    final film = _answerFor(category, winner);
    // Nearby ceremonies make plausible wrong options.
    final nearby =
        ceremonies.entries
            .where(
              (e) =>
                  e.key != winner.ceremony &&
                  !e.value.any(
                    (n) => n.winner && _answerFor(category, n) == film,
                  ),
            )
            .map((e) => e.value.first)
            .toList()
          ..sort(
            (a, b) => (a.ceremony - winner.ceremony).abs().compareTo(
              (b.ceremony - winner.ceremony).abs(),
            ),
          );
    final answer = _ceremonyLabel(winner);
    return _build(
      category: category,
      prompt: 'At which ceremony did $film win ${category.label}?',
      answer: answer,
      wrong: nearby.take(8).map(_ceremonyLabel).toSet(),
      explanation: '$film won ${category.label} at the $answer.',
    );
  }

  QuizQuestion? _build({
    required _QuizCategory category,
    required String prompt,
    required String answer,
    required Set<String> wrong,
    required String explanation,
  }) {
    final distractors = wrong.where((o) => o != answer).toList()
      ..shuffle(_random);
    if (distractors.length < optionCount - 1) return null;
    final options = [answer, ...distractors.take(optionCount - 1)]
      ..shuffle(_random);
    return QuizQuestion(
      categoryLabel: category.label,
      prompt: prompt,
      options: options,
      correctIndex: options.indexOf(answer),
      // Titles such as "They Shoot Horses, Don't They?" end the sentence.
      explanation: explanation.replaceFirstMapped(
        RegExp(r'([.?!])\.$'),
        (m) => m[1]!,
      ),
    );
  }

  /// What identifies a nominee in this category: the film title for film
  /// awards, otherwise the person (or people, for co-directors).
  static String _answerFor(_QuizCategory category, OscarWinner record) {
    if (category.isFilmAward) return record.film.trim();
    return record.nominee
        .split('|')
        .map((n) => n.trim())
        .where((n) => n.isNotEmpty)
        .join(' & ');
  }

  /// For example "67th Academy Awards (1994 films)". The first six ceremonies
  /// each covered parts of two years, which the model stores as the first one.
  static String _ceremonyLabel(OscarWinner record) {
    final n = record.ceremony;
    final suffix = switch (n % 100) {
      11 || 12 || 13 => 'th',
      _ => switch (n % 10) {
        1 => 'st',
        2 => 'nd',
        3 => 'rd',
        _ => 'th',
      },
    };
    final year = record.yearFilm;
    final years = n <= 6
        ? '$year/${((year + 1) % 100).toString().padLeft(2, '0')}'
        : '$year';
    return '$n$suffix Academy Awards ($years films)';
  }
}

class _QuizCategory {
  final String label;
  final QuizTopic topic;

  const _QuizCategory(this.label, this.topic);

  bool get isFilmAward => topic == QuizTopic.films;
}
