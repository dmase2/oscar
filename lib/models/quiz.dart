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
  ceremony('Name the ceremony', 'At which Academy Awards did they win?'),
  record('Name the record', 'Who has the most nominations or wins?');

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

/// What a quiz question is about, and what mastery is kept for.
sealed class QuizSubject {
  /// Saved with every answer, so it must not change when data is reloaded.
  String get id;

  /// The answer, as shown in a list of things to review.
  String get title;
  String get subtitle;
}

/// One award at one ceremony, with everyone nominated for it.
class OscarContest implements QuizSubject {
  OscarContest({required this.award, required List<OscarWinner> nominees})
    : assert(nominees.isNotEmpty),
      nominees = List.unmodifiable(nominees);

  final QuizAward award;
  final List<OscarWinner> nominees;

  int get ceremony => nominees.first.ceremony;
  int get year => nominees.first.yearFilm;
  int get decade => year ~/ 10 * 10;

  /// Not an ObjectBox row id: those change each time the data is reloaded.
  @override
  String get id => '${award.name}-$ceremony';

  @override
  String get title => winnerNames.join(' and ');

  @override
  String get subtitle => '${award.label}, $ceremonyLabel';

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
    final years = ceremony <= 6
        ? '$year/${((year + 1) % 100).toString().padLeft(2, '0')}'
        : '$year';
    return '${_ordinal(ceremony)} Academy Awards ($years films)';
  }
}

/// For example "67th".
String _ordinal(int n) => switch (n % 100) {
  11 || 12 || 13 => '${n}th',
  _ => switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  },
};

enum RecordMeasure { nominations, wins }

/// The awards a record is counted over. Names are part of [OscarRecord.id],
/// which is saved with every answer, so never rename one.
enum RecordScope {
  /// Every competitive award.
  overall(null, null),
  acting(QuizTopic.acting, null),
  bestActor(QuizTopic.acting, QuizAward.bestActor),
  bestActress(QuizTopic.acting, QuizAward.bestActress),
  supportingActor(QuizTopic.acting, QuizAward.supportingActor),
  supportingActress(QuizTopic.acting, QuizAward.supportingActress),
  director(QuizTopic.directing, QuizAward.director);

  const RecordScope(this.topic, this.award);

  /// Null when it spans every topic.
  final QuizTopic? topic;

  /// The single award counted, if there is just one.
  final QuizAward? award;

  /// What is counted, such as "Best Actor nominations".
  String describe(RecordMeasure measure) => switch ((this, measure)) {
    (overall, RecordMeasure.nominations) => 'Academy Award nominations',
    (overall, RecordMeasure.wins) => 'competitive Academy Awards',
    (acting, RecordMeasure.nominations) =>
      'Academy Award nominations for acting',
    (acting, RecordMeasure.wins) => 'Academy Awards for acting',
    (_, RecordMeasure.nominations) => '${award!.label} nominations',
    (_, RecordMeasure.wins) => '${award!.label} awards',
  };
}

/// A person and how many nominations or wins they have.
@immutable
class RecordHolder {
  const RecordHolder({
    required this.id,
    required this.name,
    required this.count,
    required this.films,
  });

  /// Their IMDb id.
  final String id;
  final String name;
  final int count;

  /// Films the nominations or wins were for.
  final List<String> films;
}

/// One of the people with the most nominations or wins in a [scope].
class OscarRecord implements QuizSubject {
  OscarRecord({
    required this.scope,
    required this.measure,
    required this.holder,
    required this.holdsRecord,
    required this.fewer,
    required this.throughCeremony,
  });

  final RecordScope scope;
  final RecordMeasure measure;
  final RecordHolder holder;

  /// Whether nobody else has as many.
  final bool holdsRecord;

  /// Everyone with a smaller count, closest first.
  final List<RecordHolder> fewer;

  /// The last ceremony counted.
  final int throughCeremony;

  /// For example "Best Actor nominations".
  String get what => scope.describe(measure);

  /// For example "the 98th Academy Awards".
  String get throughLabel => 'the ${_ordinal(throughCeremony)} Academy Awards';

  @override
  String get id => 'record-${scope.name}-${measure.name}-${holder.id}';

  @override
  String get title => holder.name;

  @override
  String get subtitle => '${holder.count} $what';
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

  /// Start year of a decade of films, or null for all. Records span every
  /// decade, so choosing one leaves them out.
  final int? decade;

  /// Most questions to ask. A small pool can give fewer.
  final int length;
  final bool timed;

  /// Ask only about these subjects, as when practicing a results list.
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
