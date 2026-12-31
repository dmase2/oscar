import 'quiz_progress_store.dart';
import '../models/quiz_entities.dart';
import '../objectbox.g.dart';
import 'package:quiz_core/quiz_core.dart';

/// [QuizProgressStore] on the app's ObjectBox [Store].
class ObjectBoxQuizStore implements QuizProgressStore {
  ObjectBoxQuizStore(this._store);

  final Store _store;

  Box<QuizMasteryEntity> get _mastery => _store.box<QuizMasteryEntity>();
  Box<QuizAnswerEntity> get _answers => _store.box<QuizAnswerEntity>();
  Box<QuizRunEntity> get _runs => _store.box<QuizRunEntity>();

  @override
  Stream<MasteryBook> watchMastery() => _mastery
      .query()
      .watch(triggerImmediately: true)
      .map((q) => MasteryBook(q.find().map((e) => e.toDomain())));

  @override
  Stream<List<QuizRun>> watchRuns() => _runs
      .query()
      .order(QuizRunEntity_.finishedAt)
      .watch(triggerImmediately: true)
      .map((q) => List.unmodifiable(q.find().map((e) => e.toDomain())));

  /// One write transaction, so mastery and the log can't disagree.
  @override
  Future<void> recordAnswer(AnswerEvent event) async {
    _store.runInTransaction(TxMode.write, () {
      final query = _mastery
          .query(QuizMasteryEntity_.contestId.equals(event.subjectId))
          .build();
      final existing = query.findFirst();
      query.close();
      final before =
          existing?.toDomain() ?? SubjectMastery(subjectId: event.subjectId);
      _mastery.put(
        QuizMasteryEntity.fromDomain(
          before.after(event.outcome, event.at),
          id: existing?.id ?? 0,
        ),
      );
      _answers.put(QuizAnswerEntity.fromDomain(event));
    });
  }

  @override
  Future<void> recordRun(QuizRun run) async {
    _runs.put(QuizRunEntity.fromDomain(run));
  }
}
