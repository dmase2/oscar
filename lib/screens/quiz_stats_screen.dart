import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_core/quiz_core.dart';

import '../design_system/design_system.dart';
import '../models/quiz_stats.dart';
import '../providers/quiz_providers.dart';
import '../widgets/quiz_mode_icon.dart';

/// Streak, totals, accuracy by kind of quiz, and mastery.
class QuizStatsScreen extends ConsumerWidget {
  const QuizStatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runs = ref.watch(quizRunsProvider);
    final mastery = ref.watch(quizMasteryProvider);
    final engine = ref.watch(quizEngineProvider).value;
    final now = ref.watch(quizClockProvider)();

    return Scaffold(
      appBar: AppBar(title: const Text('Quiz Statistics')),
      body: SafeArea(
        // Zeros while loading or after an error would read as lost progress.
        child: runs.hasError || mastery.hasError
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(OscarDesignTokens.space6),
                  child: Text(
                    'Your quiz progress could not be read.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : !runs.hasValue || !mastery.hasValue
            ? const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading your quiz progress',
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(OscarDesignTokens.space4),
                children: [
                  _Streak(quizStreak(runs.requireValue, now)),
                  const SizedBox(height: OscarDesignTokens.space4),
                  _Totals(runs.requireValue),
                  const SizedBox(height: OscarDesignTokens.space6),
                  const _Header('Accuracy by quiz'),
                  _Accuracy(runs.requireValue),
                  const SizedBox(height: OscarDesignTokens.space6),
                  const _Header('Mastery'),
                  const SizedBox(height: OscarDesignTokens.space2),
                  const _MasteryKey(),
                  const SizedBox(height: OscarDesignTokens.space4),
                  for (final m in masteryByGroup(
                    engine?.subjects ?? const [],
                    mastery.requireValue,
                  ))
                    _MasteryBar(m),
                ],
              ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String text;

  const _Header(this.text);

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _Streak extends StatelessWidget {
  final QuizStreak streak;

  const _Streak(this.streak);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String days(int n) => n == 1 ? '1 day' : '$n days';
    return OscarCard(
      child: MergeSemantics(
        child: Row(
          children: [
            Icon(
              Icons.local_fire_department,
              size: OscarDesignTokens.space8,
              color: streak.current > 0
                  ? OscarDesignTokens.oscarGold
                  : theme.disabledColor,
            ),
            const SizedBox(width: OscarDesignTokens.space3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    streak.current == 0
                        ? 'No streak yet'
                        : '${days(streak.current)} in a row',
                    key: const ValueKey('stats_streak'),
                    style: theme.textTheme.titleLarge,
                  ),
                  Text(
                    [
                      'Best: ${days(streak.best)}',
                      if (streak.current > 0 && !streak.playedToday)
                        'Play today to keep it going',
                    ].join(' · '),
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  final List<QuizRun> runs;

  const _Totals(this.runs);

  @override
  Widget build(BuildContext context) {
    final score = QuizScore.of(runs);
    final dailies = runs.where((r) => r.daily).length;
    return Text(
      runs.isEmpty
          ? 'No quizzes finished yet.'
          : [
              runs.length == 1 ? '1 quiz' : '${runs.length} quizzes',
              '${score.total} answered',
              if (score.percent case final percent?) '$percent% right',
              if (dailies > 0)
                dailies == 1 ? '1 daily five' : '$dailies daily fives',
            ].join(' · '),
      key: const ValueKey('stats_totals'),
      style: Theme.of(context).textTheme.bodyLarge,
    );
  }
}

class _Accuracy extends StatelessWidget {
  final List<QuizRun> runs;

  const _Accuracy(this.runs);

  @override
  Widget build(BuildContext context) {
    final scores = scoreByMode(runs);
    if (scores.isEmpty) {
      return const Text('Finish a quiz to see how you do in each kind.');
    }
    return Column(
      children: [
        for (final (:mode, :score) in scores)
          ListTile(
            key: ValueKey('accuracy_${mode?.name ?? 'mixed'}'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(quizModeIcon(mode)),
            title: Text(mode?.label ?? 'Mixed and daily'),
            subtitle: Text('${score.correct} of ${score.total} right'),
            trailing: Text(
              '${score.percent}%',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
      ],
    );
  }
}

List<(MasteryLevel?, String, Color)> _levels(ColorScheme scheme) => [
  (MasteryLevel.mastered, MasteryLevel.mastered.label, scheme.primary),
  (
    MasteryLevel.familiar,
    MasteryLevel.familiar.label,
    scheme.primary.withValues(alpha: 0.6),
  ),
  (
    MasteryLevel.learning,
    MasteryLevel.learning.label,
    scheme.primary.withValues(alpha: 0.3),
  ),
  (null, 'Not tried', scheme.onSurface.withValues(alpha: 0.1)),
];

/// What the bar colors mean. Each bar also gives its counts in words.
class _MasteryKey extends StatelessWidget {
  const _MasteryKey();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExcludeSemantics(
      child: Wrap(
        spacing: OscarDesignTokens.space4,
        runSpacing: OscarDesignTokens.space1,
        children: [
          for (final (_, label, color) in _levels(theme.colorScheme))
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 12, height: 12, color: color),
                const SizedBox(width: OscarDesignTokens.space1),
                Text(label, style: theme.textTheme.bodySmall),
              ],
            ),
        ],
      ),
    );
  }
}

class _MasteryBar extends StatelessWidget {
  final GroupMastery mastery;

  const _MasteryBar(this.mastery);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final levels = _levels(theme.colorScheme);
    return Padding(
      key: ValueKey('mastery_${mastery.name}'),
      padding: const EdgeInsets.only(bottom: OscarDesignTokens.space4),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(mastery.label, style: theme.textTheme.bodyLarge),
            const SizedBox(height: OscarDesignTokens.space1),
            ClipRRect(
              borderRadius: BorderRadius.circular(OscarDesignTokens.radiusSm),
              child: SizedBox(
                height: 10,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (level, _, color) in levels)
                      if (mastery.of(level) > 0)
                        Expanded(
                          flex: mastery.of(level),
                          child: ColoredBox(color: color),
                        ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: OscarDesignTokens.space1),
            Text(
              '${[for (final (level, label, _) in levels)
                if (level != null) '${mastery.of(level)} ${label.toLowerCase()}'].join(', ')}'
              ' of ${mastery.total}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
