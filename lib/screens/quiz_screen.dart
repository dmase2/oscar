import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/quiz_providers.dart';
import '../widgets/quiz_home.dart';
import '../widgets/quiz_question_view.dart';
import '../widgets/quiz_results_view.dart';

/// The quiz home, a running quiz, or its results.
class QuizScreen extends ConsumerWidget {
  const QuizScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(quizControllerProvider)) {
        null => const QuizHome(),
        final s when s.finished => QuizResultsView(session: s),
        final s => QuizQuestionView(session: s),
      };
}
