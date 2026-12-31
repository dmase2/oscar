import 'package:quiz_core/quiz_core.dart';

/// Saved quiz progress. Screens and controllers use this, never the
/// database behind it.
abstract interface class QuizProgressStore implements QuizStore {
  /// Every finished quiz, oldest first, now and after each change.
  Stream<List<QuizRun>> watchRuns();
}
