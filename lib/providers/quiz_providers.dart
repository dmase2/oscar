import 'dart:math';

import 'package:flutter/material.dart' show DateUtils, debugPrint;
import 'package:flutter/services.dart';
import 'package:quiz_core/quiz_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../models/quiz.dart';
import '../repositories/objectbox_quiz_store.dart';
import '../repositories/quiz_progress_store.dart';
import '../services/quiz_engine.dart';
import 'oscar_providers.dart';

part 'quiz_providers.g.dart';

/// Writes questions from the Oscar data; loading or failed when that is.
@Riverpod(keepAlive: true)
AsyncValue<QuizEngine> quizEngine(Ref ref) =>
    ref.watch(oscarDataProvider).whenData(QuizEngine.new);

/// The time now. Override in tests.
@Riverpod(keepAlive: true)
DateTime Function() quizClock(Ref ref) => DateTime.now;

/// Randomness for building quizzes. Override with a seeded one in tests.
@Riverpod(keepAlive: true)
Random quizRandom(Ref ref) => Random();

@Riverpod(keepAlive: true)
QuizProgressStore quizStore(Ref ref) =>
    ObjectBoxQuizStore(ref.watch(databaseServiceProvider).store);

/// Mastery for every contest asked about, kept up to date.
@Riverpod(keepAlive: true)
Stream<MasteryBook> quizMastery(Ref ref) =>
    ref.watch(quizStoreProvider).watchMastery();

/// Every finished quiz, oldest first.
@Riverpod(keepAlive: true)
Stream<List<QuizRun>> quizRuns(Ref ref) =>
    ref.watch(quizStoreProvider).watchRuns();

/// Whether today's daily five has been finished.
@riverpod
bool dailyDoneToday(Ref ref) {
  final now = ref.watch(quizClockProvider)();
  final runs = ref.watch(quizRunsProvider).value ?? const <QuizRun>[];
  return runs.any((r) => r.daily && DateUtils.isSameDay(r.finishedAt, now));
}

/// The quiz being played, or null on the quiz home.
///
/// Keep-alive, so leaving the screen mid-quiz doesn't lose it. [QuizPlayer]
/// saves each answer as it is given, so quitting early keeps what was
/// learned.
@Riverpod(keepAlive: true)
class QuizController extends _$QuizController {
  late QuizPlayer<Question, QuizSetup> _player;

  @override
  OscarQuiz? build() {
    _player = QuizPlayer(
      deck: quizDeck,
      openStore: () async => ref.read(quizStoreProvider),
      clock: () => ref.read(quizClockProvider)(),
      onChanged: (quiz) => state = quiz,
      onAnswered: (outcome) async {
        if (outcome.isRight) await HapticFeedback.mediumImpact();
      },
      onError: (what, error, stack) => debugPrint('$what: $error\n$stack'),
    );
    return null;
  }

  /// Starts a quiz. Returns false, and changes nothing, when no questions
  /// fit [setup].
  bool start(QuizSetup setup) {
    final engine = ref.read(quizEngineProvider).value;
    if (engine == null) return false;
    return _player.start(
      engine.build(setup, random: ref.read(quizRandomProvider)),
      setup: setup,
      skill: setup.mode?.name,
    );
  }

  /// Starts today's daily five. Returns false if it could not be built, and
  /// throws if progress can't be read.
  Future<bool> startDaily() async {
    final engine = ref.read(quizEngineProvider).value;
    if (engine == null) return false;
    final mastery = await _player.readMastery();
    return _player.start(
      engine.dailyFive(mastery: mastery, date: ref.read(quizClockProvider)()),
      daily: true,
    );
  }

  void showHint() => _player.showHint();

  /// Answers the current question, or null when time ran out. A double tap
  /// can't answer or record twice.
  Future<AnswerOutcome?> answer(String? optionId) => _player.answer(optionId);

  /// Moves to the next question, or finishes after the last.
  Future<void> next() => _player.next();

  /// Ends the quiz and records it. Ending before answering anything just
  /// leaves the quiz.
  Future<void> finish() => _player.finish();

  /// Leaves the quiz, or its results, for the quiz home.
  void close() => _player.close();
}
