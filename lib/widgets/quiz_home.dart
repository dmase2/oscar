import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_core/quiz_core.dart';

import '../design_system/design_system.dart';
import '../models/quiz.dart';
import '../providers/quiz_providers.dart';
import '../screens/quiz_stats_screen.dart';
import '../services/quiz_engine.dart';
import 'oscars_app_drawer_widget.dart';
import 'quiz_mode_icon.dart';
import 'quiz_setup_sheet.dart';

/// The quiz screen when no quiz is running: the daily five, mastery so far,
/// and every kind of question.
class QuizHome extends ConsumerWidget {
  const QuizHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Oscar Quiz')),
    drawer: const OscarsAppDrawer(selected: 'quiz'),
    body: switch (ref.watch(quizEngineProvider)) {
      AsyncValue(value: final engine?) when engine.contests.isNotEmpty =>
        _Content(engine),
      AsyncValue(hasValue: true) => const _Message(
        'No Oscar data is loaded. Reload it from Settings, then try again.',
      ),
      AsyncValue(hasError: true) => const _Message(
        'The Oscar data could not be loaded, so there is nothing to ask about.',
      ),
      _ => const Center(
        child: CircularProgressIndicator(
          semanticsLabel: 'Loading the Oscar data',
        ),
      ),
    },
  );
}

class _Message extends StatelessWidget {
  final String text;

  const _Message(this.text);

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(OscarDesignTokens.space6),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}

class _Content extends StatelessWidget {
  final QuizEngine engine;

  const _Content(this.engine);

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(OscarDesignTokens.space4),
    children: [
      const _DailyCard(),
      const SizedBox(height: OscarDesignTokens.space6),
      _MasterySummary(engine),
      ListTile(
        key: const ValueKey('quiz_stats'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.bar_chart),
        title: const Text('Quiz statistics'),
        subtitle: const Text('Your streak, accuracy and mastery by award.'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const QuizStatsScreen()),
        ),
      ),
      const SizedBox(height: OscarDesignTokens.space6),
      Semantics(
        header: true,
        child: Text(
          'Choose a quiz',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      for (final mode in <QuizMode?>[null, ...QuizMode.values])
        ListTile(
          key: ValueKey('mode_${mode?.name ?? 'mixed'}'),
          contentPadding: EdgeInsets.zero,
          leading: Icon(quizModeIcon(mode)),
          title: Text(mode?.label ?? 'Mixed'),
          subtitle: Text(mode?.description ?? 'A bit of everything.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showQuizSetupSheet(context, mode: mode),
        ),
    ],
  );
}

class _DailyCard extends ConsumerStatefulWidget {
  const _DailyCard();

  @override
  ConsumerState<_DailyCard> createState() => _DailyCardState();
}

class _DailyCardState extends ConsumerState<_DailyCard> {
  bool _starting = false;

  Future<void> _start() async {
    if (_starting) return;
    setState(() => _starting = true);
    String? problem;
    try {
      if (!await ref.read(quizControllerProvider.notifier).startDaily()) {
        problem = 'The daily five could not be built.';
      }
    } catch (e, stack) {
      debugPrint('Could not start the daily five: $e\n$stack');
      problem = 'Your quiz progress could not be read.';
    }
    if (!mounted) return;
    setState(() => _starting = false);
    if (problem != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(problem)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final done = ref.watch(dailyDoneTodayProvider);
    return OscarCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            done ? 'Daily five: done for today' : 'Daily five',
            style: text.titleLarge,
          ),
          const SizedBox(height: OscarDesignTokens.space1),
          Text(
            done
                ? 'Come back tomorrow for a new set, or play again.'
                : 'Five of the big awards since '
                      '${QuizEngine.dailyFromYear}, picked from those you know '
                      'least or have not seen in a while.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: OscarDesignTokens.space3),
          OscarButton(
            key: const ValueKey('daily_start'),
            text: done ? 'Play again' : 'Start the daily five',
            isFullWidth: true,
            isLoading: _starting,
            onPressed: _start,
          ),
        ],
      ),
    );
  }
}

class _MasterySummary extends ConsumerWidget {
  final QuizEngine engine;

  const _MasterySummary(this.engine);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final mastery = ref.watch(quizMasteryProvider);
    final counts = (mastery.value ?? MasteryBook.empty).countLevels(
      engine.subjects.map((s) => s.id),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Your mastery', style: text.titleMedium),
        ),
        const SizedBox(height: OscarDesignTokens.space1),
        // Zeros here would read as lost progress.
        if (mastery.hasError)
          const Text('Your quiz progress could not be read.')
        else ...[
          Text(
            'Across ${engine.contests.length} awards and '
            '${engine.records.length} records. Four right answers in a row, '
            'without a hint, master one.',
            style: text.bodySmall,
          ),
          const SizedBox(height: OscarDesignTokens.space2),
          Wrap(
            spacing: OscarDesignTokens.space2,
            runSpacing: OscarDesignTokens.space2,
            children: [
              for (final level in [...MasteryLevel.values.reversed, null])
                Chip(
                  key: ValueKey('mastery_${level?.name ?? 'unseen'}'),
                  label: Text(
                    '${level?.label ?? 'Not tried'}: ${counts[level]}',
                  ),
                  // The light chip theme sets no label colour of its own.
                  labelStyle: text.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
