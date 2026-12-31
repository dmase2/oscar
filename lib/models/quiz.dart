/// The subject area a quiz draws its questions from.
enum QuizTopic {
  mixed('Mixed'),
  acting('Acting'),
  directing('Directing'),
  films('Films');

  const QuizTopic(this.label);

  final String label;
}

/// A single multiple-choice question.
class QuizQuestion {
  final String categoryLabel;
  final String prompt;
  final List<String> options;
  final int correctIndex;

  /// A sentence stating the correct fact, shown once the user has answered.
  final String explanation;

  const QuizQuestion({
    required this.categoryLabel,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  String get correctAnswer => options[correctIndex];
}
