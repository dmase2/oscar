import 'package:objectbox/objectbox.dart';
import 'package:quiz_core/quiz_core.dart';

/// ObjectBox row for a [SubjectMastery]: one per contest asked about.
@Entity()
class QuizMasteryEntity {
  QuizMasteryEntity({
    this.id = 0,
    required this.contestId,
    this.box = 0,
    this.attempts = 0,
    this.correct = 0,
    this.lastSeenAt,
  });

  factory QuizMasteryEntity.fromDomain(SubjectMastery m, {int id = 0}) =>
      QuizMasteryEntity(
        id: id,
        contestId: m.subjectId,
        box: m.box,
        attempts: m.attempts,
        correct: m.correct,
        lastSeenAt: m.lastSeen,
      );

  @Id()
  int id;

  /// A `OscarContest` id, not a ObjectBox row id: those change each
  /// time the data is reloaded.
  @Unique(onConflict: ConflictStrategy.replace)
  @Index()
  String contestId;

  int box;
  int attempts;
  int correct;

  @Property(type: PropertyType.date)
  DateTime? lastSeenAt;

  /// Clamps stored values into range, so a bad row can't break the level.
  SubjectMastery toDomain() => SubjectMastery(
    subjectId: contestId,
    box: box.clamp(0, SubjectMastery.maxBox),
    attempts: attempts < 0 ? 0 : attempts,
    correct: correct < 0 ? 0 : correct,
    lastSeen: lastSeenAt,
  );
}

/// ObjectBox row for an [AnswerEvent]: one line of the answer log. Rows are
/// only ever added.
@Entity()
class QuizAnswerEntity {
  QuizAnswerEntity({
    this.id = 0,
    required this.answerId,
    required this.deck,
    required this.contestId,
    required this.mode,
    required this.outcome,
    required this.answeredAt,
  });

  factory QuizAnswerEntity.fromDomain(AnswerEvent e) => QuizAnswerEntity(
    answerId: e.id,
    deck: e.deck,
    contestId: e.subjectId,
    mode: e.skill,
    outcome: e.outcome.name,
    answeredAt: e.at,
  );

  @Id()
  int id;

  /// [AnswerEvent.id].
  @Unique(onConflict: ConflictStrategy.replace)
  @Index()
  String answerId;

  String deck;
  String contestId;

  /// A `QuizMode` name.
  String mode;

  /// An [AnswerOutcome] name.
  String outcome;

  @Property(type: PropertyType.date)
  DateTime answeredAt;
}

/// ObjectBox row for a finished [QuizRun].
@Entity()
class QuizRunEntity {
  QuizRunEntity({
    this.id = 0,
    required this.finishedAt,
    this.mode,
    required this.correct,
    required this.total,
    this.daily = false,
  });

  factory QuizRunEntity.fromDomain(QuizRun r) => QuizRunEntity(
    finishedAt: r.finishedAt,
    mode: r.skill,
    correct: r.correct,
    total: r.total,
    daily: r.daily,
  );

  @Id()
  int id;

  @Property(type: PropertyType.date)
  @Index()
  DateTime finishedAt;

  /// A `QuizMode` name, or null for a mix.
  String? mode;
  int correct;
  int total;
  bool daily;

  QuizRun toDomain() => QuizRun(
    finishedAt: finishedAt,
    skill: mode,
    correct: correct,
    total: total,
    daily: daily,
  );
}
