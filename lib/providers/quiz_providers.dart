import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/quiz.dart';
import '../services/quiz_generator.dart';
import 'oscar_providers.dart';

/// Number of questions in a full quiz.
const kQuizLength = 10;

enum QuizStatus { setup, loading, inProgress, finished }

@immutable
class QuizState {
  final QuizStatus status;
  final QuizTopic topic;

  /// Start year of the chosen decade, or null for all decades.
  final int? decade;
  final List<QuizQuestion> questions;

  /// Chosen option index for each answered question, in order.
  final List<int> answers;
  final int currentIndex;
  final bool isNewBest;

  /// Why a quiz couldn't be started, shown on the setup view.
  final String? message;

  const QuizState({
    this.status = QuizStatus.setup,
    this.topic = QuizTopic.mixed,
    this.decade,
    this.questions = const [],
    this.answers = const [],
    this.currentIndex = 0,
    this.isNewBest = false,
    this.message,
  });

  QuizQuestion get currentQuestion => questions[currentIndex];

  /// The option chosen for the current question, or null if unanswered.
  int? get selectedOption =>
      currentIndex < answers.length ? answers[currentIndex] : null;

  bool get isLastQuestion => currentIndex == questions.length - 1;

  int get score {
    var total = 0;
    for (var i = 0; i < answers.length; i++) {
      if (answers[i] == questions[i].correctIndex) total++;
    }
    return total;
  }

  QuizState copyWith({
    QuizStatus? status,
    List<int>? answers,
    int? currentIndex,
    bool? isNewBest,
  }) => QuizState(
    status: status ?? this.status,
    topic: topic,
    decade: decade,
    questions: questions,
    answers: answers ?? this.answers,
    currentIndex: currentIndex ?? this.currentIndex,
    isNewBest: isNewBest ?? this.isNewBest,
  );
}

final quizGeneratorProvider = Provider<QuizGenerator>((ref) => QuizGenerator());

/// Not auto-disposed, so a quiz in progress survives a trip to another screen.
final quizProvider = NotifierProvider<QuizNotifier, QuizState>(
  QuizNotifier.new,
);

class QuizNotifier extends Notifier<QuizState> {
  @override
  QuizState build() => const QuizState();

  void selectTopic(QuizTopic topic) {
    if (state.status != QuizStatus.setup) return;
    state = QuizState(topic: topic, decade: state.decade);
  }

  void selectDecade(int? decade) {
    if (state.status != QuizStatus.setup) return;
    state = QuizState(topic: state.topic, decade: decade);
  }

  /// Starts a new quiz with the current topic and decade.
  Future<void> start() async {
    if (state.status == QuizStatus.loading ||
        state.status == QuizStatus.inProgress) {
      return;
    }
    final topic = state.topic;
    final decade = state.decade;
    state = QuizState(status: QuizStatus.loading, topic: topic, decade: decade);

    String message;
    try {
      final records = await ref.read(oscarDataProvider.future);
      final questions = ref
          .read(quizGeneratorProvider)
          .generate(records, topic: topic, decade: decade, count: kQuizLength);
      if (questions.isNotEmpty) {
        state = QuizState(
          status: QuizStatus.inProgress,
          topic: topic,
          decade: decade,
          questions: questions,
        );
        return;
      }
      message = records.isEmpty
          ? 'No Oscar data is loaded. Reload it from Settings, then try again.'
          : 'There are no questions for this topic and decade. '
                'Try a different combination.';
    } catch (e) {
      debugPrint('Failed to start quiz: $e');
      message = 'The Oscar data could not be loaded. Please try again.';
    }
    state = QuizState(topic: topic, decade: decade, message: message);
  }

  /// Records an answer. Only the first answer to each question counts.
  void answer(int option) {
    if (state.status != QuizStatus.inProgress || state.selectedOption != null) {
      return;
    }
    state = state.copyWith(answers: [...state.answers, option]);
  }

  /// Moves on from an answered question, finishing the quiz after the last.
  Future<void> next() async {
    if (state.status != QuizStatus.inProgress || state.selectedOption == null) {
      return;
    }
    if (!state.isLastQuestion) {
      state = state.copyWith(currentIndex: state.currentIndex + 1);
      return;
    }
    state = state.copyWith(status: QuizStatus.finished);
    await _recordBest();
  }

  /// Returns to the setup view, keeping the chosen topic and decade.
  void reset() {
    if (state.status == QuizStatus.loading) return;
    state = QuizState(topic: state.topic, decade: state.decade);
  }

  Future<void> _recordBest() async {
    final finished = state;
    // A short quiz isn't comparable with a full one.
    if (finished.questions.length < kQuizLength) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _bestScoreKey(finished.topic, finished.decade);
      final previous = prefs.getInt(key);
      if (finished.score <= (previous ?? 0)) return;
      await prefs.setInt(key, finished.score);
      ref.invalidate(quizBestScoreProvider);
      // The user may have moved on while this was saving.
      if (identical(state, finished)) state = state.copyWith(isNewBest: true);
    } catch (e) {
      debugPrint('Failed to save best quiz score: $e');
    }
  }
}

String _bestScoreKey(QuizTopic topic, int? decade) =>
    'quiz_best_${topic.name}_${decade ?? 'all'}';

/// Best score out of [kQuizLength] for a topic and decade, or null if none.
final quizBestScoreProvider = FutureProvider.autoDispose
    .family<int?, ({QuizTopic topic, int? decade})>((ref, selection) async {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_bestScoreKey(selection.topic, selection.decade));
    });
