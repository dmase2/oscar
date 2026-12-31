import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_system/design_system.dart';
import '../models/quiz.dart';
import '../providers/oscar_providers.dart';
import '../providers/quiz_providers.dart';
import '../widgets/option_chip.dart';
import '../widgets/oscars_app_drawer_widget.dart';
import '../widgets/quiz_option_tile.dart';

class QuizScreen extends ConsumerWidget {
  const QuizScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quiz = ref.watch(quizProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Oscar Quiz'),
        actions: [
          if (quiz.status == QuizStatus.inProgress)
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'End quiz',
              onPressed: () => _confirmEnd(context, ref),
            ),
        ],
      ),
      drawer: const OscarsAppDrawer(selected: 'quiz'),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: OscarDesignTokens.breakpointSm,
            ),
            child: SingleChildScrollView(
              // A new key per question starts each one scrolled to the top.
              key: ValueKey((quiz.status, quiz.currentIndex)),
              padding: const EdgeInsets.all(OscarDesignTokens.space4),
              child: switch (quiz.status) {
                QuizStatus.setup ||
                QuizStatus.loading => _SetupView(quiz: quiz),
                QuizStatus.inProgress => _QuestionView(quiz: quiz),
                QuizStatus.finished => _ResultsView(quiz: quiz),
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmEnd(BuildContext context, WidgetRef ref) async {
    final end = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End this quiz?'),
        content: const Text('Your progress will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep playing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('End quiz'),
          ),
        ],
      ),
    );
    if (end != true || !context.mounted) return;
    HapticFeedback.heavyImpact();
    ref.read(quizProvider.notifier).reset();
  }
}

class _SetupView extends ConsumerWidget {
  final QuizState quiz;

  const _SetupView({required this.quiz});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notifier = ref.read(quizProvider.notifier);
    final isLoading = quiz.status == QuizStatus.loading;
    final decades = ref.watch(availableDecadesProvider).value ?? const <int>[];
    final best = ref
        .watch(quizBestScoreProvider((topic: quiz.topic, decade: quiz.decade)))
        .value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Test your Oscar knowledge', style: theme.textTheme.headlineSmall),
        const SizedBox(height: OscarDesignTokens.space2),
        Text(
          'Up to $kQuizLength multiple-choice questions about winners from '
          'Academy Awards history.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: OscarDesignTokens.space6),
        Text('Topic', style: theme.textTheme.titleMedium),
        const SizedBox(height: OscarDesignTokens.space2),
        Wrap(
          spacing: OscarDesignTokens.space2,
          runSpacing: OscarDesignTokens.space2,
          children: [
            for (final topic in QuizTopic.values)
              OptionChip(
                label: topic.label,
                selected: quiz.topic == topic,
                onSelected: isLoading
                    ? null
                    : () => notifier.selectTopic(topic),
              ),
          ],
        ),
        const SizedBox(height: OscarDesignTokens.space6),
        Text('Decade', style: theme.textTheme.titleMedium),
        const SizedBox(height: OscarDesignTokens.space2),
        DropdownButton<int?>(
          isExpanded: true,
          // Until the decades have loaded, only "All decades" can be shown.
          value: decades.contains(quiz.decade) ? quiz.decade : null,
          items: [
            const DropdownMenuItem(value: null, child: Text('All decades')),
            for (final decade in decades)
              DropdownMenuItem(value: decade, child: Text('${decade}s')),
          ],
          onChanged: isLoading ? null : notifier.selectDecade,
        ),
        const SizedBox(height: OscarDesignTokens.space6),
        if (best != null) ...[
          Text(
            'Best score: $best / $kQuizLength',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: OscarDesignTokens.space4),
        ],
        if (quiz.message case final message?) ...[
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: OscarDesignTokens.space4),
        ],
        OscarButton(
          text: 'Start quiz',
          isFullWidth: true,
          isLoading: isLoading,
          onPressed: notifier.start,
        ),
      ],
    );
  }
}

class _QuestionView extends ConsumerWidget {
  final QuizState quiz;

  const _QuestionView({required this.quiz});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final question = quiz.currentQuestion;
    final selected = quiz.selectedOption;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          // Wraps rather than overflowing at large text sizes.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                'Question ${quiz.currentIndex + 1} of '
                '${quiz.questions.length}',
                style: theme.textTheme.bodyMedium,
              ),
              Text('Score: ${quiz.score}', style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
        const SizedBox(height: OscarDesignTokens.space2),
        LinearProgressIndicator(
          value: quiz.answers.length / quiz.questions.length,
        ),
        const SizedBox(height: OscarDesignTokens.space6),
        Text(question.categoryLabel, style: theme.textTheme.labelLarge),
        const SizedBox(height: OscarDesignTokens.space1),
        Text(question.prompt, style: theme.textTheme.titleLarge),
        const SizedBox(height: OscarDesignTokens.space5),
        for (final (index, option) in question.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: OscarDesignTokens.space3),
            child: QuizOptionTile(
              text: option,
              result: switch (selected) {
                null => QuizOptionResult.unanswered,
                _ when index == question.correctIndex =>
                  QuizOptionResult.correct,
                _ when index == selected => QuizOptionResult.incorrect,
                _ => QuizOptionResult.notChosen,
              },
              onTap: selected != null
                  ? null
                  : () {
                      if (index == question.correctIndex) {
                        HapticFeedback.mediumImpact();
                      }
                      ref.read(quizProvider.notifier).answer(index);
                    },
            ),
          ),
        if (selected != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              '${selected == question.correctIndex ? 'Correct!' : 'Not quite.'} '
              '${question.explanation}',
              style: theme.textTheme.bodyLarge,
            ),
          ),
          const SizedBox(height: OscarDesignTokens.space4),
          OscarButton(
            text: quiz.isLastQuestion ? 'See results' : 'Next question',
            isFullWidth: true,
            onPressed: ref.read(quizProvider.notifier).next,
          ),
        ],
      ],
    );
  }
}

class _ResultsView extends ConsumerWidget {
  final QuizState quiz;

  const _ResultsView({required this.quiz});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notifier = ref.read(quizProvider.notifier);
    final total = quiz.questions.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Column(
            children: [
              const Icon(
                Icons.emoji_events,
                size: OscarDesignTokens.space16,
                color: OscarDesignTokens.oscarGold,
              ),
              Text(
                'You scored ${quiz.score} / $total',
                style: theme.textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              if (quiz.isNewBest)
                Text('New best score!', style: theme.textTheme.titleMedium),
            ],
          ),
        ),
        const SizedBox(height: OscarDesignTokens.space6),
        OscarButton(
          text: 'Play again',
          isFullWidth: true,
          onPressed: notifier.start,
        ),
        const SizedBox(height: OscarDesignTokens.space2),
        OscarButton(
          text: 'Change topic',
          variant: OscarButtonVariant.secondary,
          isFullWidth: true,
          onPressed: notifier.reset,
        ),
        const SizedBox(height: OscarDesignTokens.space6),
        Text('Review', style: theme.textTheme.titleMedium),
        for (final (index, question) in quiz.questions.indexed)
          _ReviewTile(question: question, answer: quiz.answers[index]),
      ],
    );
  }
}

class _ReviewTile extends StatelessWidget {
  final QuizQuestion question;
  final int answer;

  const _ReviewTile({required this.question, required this.answer});

  @override
  Widget build(BuildContext context) {
    final isCorrect = answer == question.correctIndex;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        isCorrect ? Icons.check_circle : Icons.cancel,
        color: isCorrect ? OscarDesignTokens.success : OscarDesignTokens.error,
        semanticLabel: isCorrect ? 'Correct' : 'Incorrect',
      ),
      title: Text(question.prompt),
      subtitle: Text(
        isCorrect
            ? question.correctAnswer
            : 'Your answer: ${question.options[answer]}\n'
                  'Correct answer: ${question.correctAnswer}',
      ),
    );
  }
}
