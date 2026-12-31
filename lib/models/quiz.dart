import 'package:flutter/foundation.dart';
import 'package:quiz_core/quiz_core.dart';

import 'oscar_winner.dart';

/// Names this app in the answer log. Saved with every answer, so never
/// change it.
const String quizDeck = 'oscars';

/// A quiz being played, or just finished.
typedef OscarQuiz = QuizSession<Question, QuizSetup>;

/// The kinds of question. Their names are saved with every answer and quiz,
/// so never rename one.
enum QuizMode {
  winner('Name the winner', 'Who, or which film, took the award?'),
  film('Name the film', 'Which film did they win it for?'),
  ceremony('Name the ceremony', 'At which Academy Awards did they win?');

  const QuizMode(this.label, this.description);

  final String label;
  final String description;
}

enum QuizTopic {
  acting('Acting'),
  directing('Directing'),
  films('Films');

  const QuizTopic(this.label);

  final String label;
}

/// The awards asked about. Their names are part of [OscarContest.id], which
/// is saved with every answer, so never rename one.
enum QuizAward {
  bestActor('ACTOR IN A LEADING ROLE', 'Best Actor', QuizTopic.acting),
  bestActress('ACTRESS IN A LEADING ROLE', 'Best Actress', QuizTopic.acting),
  supportingActor(
    'ACTOR IN A SUPPORTING ROLE',
    'Best Supporting Actor',
    QuizTopic.acting,
  ),
  supportingActress(
    'ACTRESS IN A SUPPORTING ROLE',
    'Best Supporting Actress',
    QuizTopic.acting,
  ),
  director('DIRECTING', 'Best Director', QuizTopic.directing),
  bestPicture('BEST PICTURE', 'Best Picture', QuizTopic.films),
  animatedFeature(
    'ANIMATED FEATURE FILM',
    'Best Animated Feature',
    QuizTopic.films,
  ),
  internationalFeature(
    'INTERNATIONAL FEATURE FILM',
    'Best International Feature',
    QuizTopic.films,
  );

  const QuizAward(this.canonCategory, this.label, this.topic);

  /// [OscarWinner.canonCategory] of this award's nominees.
  final String canonCategory;
  final String label;
  final QuizTopic topic;

  /// Whether the film itself is the nominee, rather than a person.
  bool get isForFilm => topic == QuizTopic.films;
}

/// One award at one ceremony, with everyone nominated for it: the subject of
/// a quiz question, and what mastery is kept for.
class OscarContest {
  OscarContest({required this.award, required List<OscarWinner> nominees})
    : assert(nominees.isNotEmpty),
      nominees = List.unmodifiable(nominees);

  final QuizAward award;
  final List<OscarWinner> nominees;

  int get ceremony => nominees.first.ceremony;
  int get year => nominees.first.yearFilm;
  int get decade => year ~/ 10 * 10;

  /// Saved with every answer. Not an ObjectBox row id: those change each
  /// time the data is reloaded.
  String get id => '${award.name}-$ceremony';

  /// Usually one; two when the award was tied. A person who won for several
  /// films has a record for each.
  late final List<OscarWinner> winners = List.unmodifiable(
    nominees.where((n) => n.winner),
  );

  late final Set<String> winnerNames = {for (final w in winners) nameOf(w)};

  /// Nominees who lost, by name. Never includes a winner who was also
  /// nominated for another film.
  late final Set<String> losingNames = {
    for (final n in nominees) nameOf(n),
  }.difference(winnerNames);

  late final Set<String> losingFilms = {
    for (final n in nominees)
      if (n.film.trim().isNotEmpty) n.film.trim(),
  }.difference({for (final w in winners) w.film.trim()});

  /// The film title for a film award, otherwise the person, or people for
  /// co-directors.
  String nameOf(OscarWinner nominee) => nameFor(award, nominee);

  static String nameFor(QuizAward award, OscarWinner nominee) => award.isForFilm
      ? nominee.film.trim()
      : nominee.nominee
            .split('|')
            .map((n) => n.trim())
            .where((n) => n.isNotEmpty)
            .join(' & ');

  /// For example "67th Academy Awards (1994 films)". The first six
  /// ceremonies each covered parts of two years; [year] is the first.
  String get ceremonyLabel {
    final suffix = switch (ceremony % 100) {
      11 || 12 || 13 => 'th',
      _ => switch (ceremony % 10) {
        1 => 'st',
        2 => 'nd',
        3 => 'rd',
        _ => 'th',
      },
    };
    final years = ceremony <= 6
        ? '$year/${((year + 1) % 100).toString().padLeft(2, '0')}'
        : '$year';
    return '$ceremony$suffix Academy Awards ($years films)';
  }
}

/// What the player chose on the setup sheet.
@immutable
class QuizSetup {
  const QuizSetup({
    this.mode,
    this.topic,
    this.decade,
    this.length = 10,
    this.timed = false,
    this.onlyIds,
  });

  /// Seconds allowed per question when [timed].
  static const int secondsPerQuestion = 20;

  /// Lengths offered on the setup sheet.
  static const List<int> lengths = [5, 10, 20];

  /// One kind of question, or null for a mix.
  final QuizMode? mode;

  /// One group of awards, or null for all.
  final QuizTopic? topic;

  /// Start year of a decade of films, or null for all.
  final int? decade;

  /// Most questions to ask. A small pool can give fewer.
  final int length;
  final bool timed;

  /// Ask only about these contests, as when practicing a results list.
  final Set<String>? onlyIds;

  QuizSetup copyWith({
    QuizMode? Function()? mode,
    QuizTopic? Function()? topic,
    int? Function()? decade,
    int? length,
    bool? timed,
  }) => QuizSetup(
    mode: mode != null ? mode() : this.mode,
    topic: topic != null ? topic() : this.topic,
    decade: decade != null ? decade() : this.decade,
    length: length ?? this.length,
    timed: timed ?? this.timed,
    onlyIds: onlyIds,
  );
}
