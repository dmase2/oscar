import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_system/design_system.dart';
import '../models/quiz.dart';
import '../providers/quiz_providers.dart';
import 'oscars_app_drawer_widget.dart';

/// The score of a finished quiz and the awards to review.
class QuizResultsView extends ConsumerWidget {
  final OscarQuiz session;

  const QuizResultsView({super.key, required this.session});

  void _practice(BuildContext context, WidgetRef ref) {
    final ids = session.toReview;
    final ok = ref
        .read(quizControllerProvider.notifier)
        .start(
          QuizSetup(
            mode: session.setup?.mode,
            onlyIds: ids.toSet(),
            length: ids.length,
          ),
        );
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Those could not be practiced.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final engine = ref.watch(quizEngineProvider).value;
    final mastery = ref.watch(quizMasteryProvider).value;
    final review = session.toReview;
    final total = session.answeredCount;

    return Scaffold(
      appBar: AppBar(
        title: Text(session.daily ? 'Daily five results' : 'Results'),
      ),
      drawer: const OscarsAppDrawer(selected: 'quiz'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(OscarDesignTokens.space4),
          children: [
            const Icon(
              Icons.emoji_events,
              size: OscarDesignTokens.space16,
              color: OscarDesignTokens.oscarGold,
            ),
            Text(
              '${session.correctCount} of $total correct',
              key: const ValueKey('results_score'),
              textAlign: TextAlign.center,
              style: text.headlineMedium,
            ),
            if (session.hintedCount > 0)
              Text(
                '${session.hintedCount} with a hint.',
                textAlign: TextAlign.center,
              ),
            if (total < session.questions.length)
              Text(
                'Ended after $total of ${session.questions.length} questions.',
                textAlign: TextAlign.center,
              ),
            if (session.saveFailed)
              Padding(
                padding: const EdgeInsets.only(top: OscarDesignTokens.space3),
                child: Text(
                  'Some of this quiz could not be saved, so your mastery may '
                  'be out of date.',
                  key: const ValueKey('results_save_failed'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            const SizedBox(height: OscarDesignTokens.space6),
            if (review.isNotEmpty) ...[
              OscarButton(
                key: const ValueKey('results_practice'),
                text: review.length == 1
                    ? 'Practice this one'
                    : 'Practice these',
                isFullWidth: true,
                onPressed: () => _practice(context, ref),
              ),
              const SizedBox(height: OscarDesignTokens.space2),
            ],
            OscarButton(
              key: const ValueKey('results_done'),
              text: 'Done',
              variant: OscarButtonVariant.secondary,
              isFullWidth: true,
              onPressed: ref.read(quizControllerProvider.notifier).close,
            ),
            const SizedBox(height: OscarDesignTokens.space6),
            Semantics(
              header: true,
              child: Text(
                review.isEmpty ? 'Nothing to review' : 'To review',
                style: text.titleMedium,
              ),
            ),
            if (review.isEmpty)
              const Text('Every answer was right without a hint.'),
            for (final id in review)
              if (engine?.byId(id) case final contest?)
                ListTile(
                  key: ValueKey('review_$id'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(contest.winnerNames.join(' and ')),
                  subtitle: Text(
                    '${contest.award.label}, ${contest.ceremonyLabel}',
                  ),
                  trailing: Text(mastery?.levelOf(id)?.label ?? ''),
                ),
          ],
        ),
      ),
    );
  }
}
