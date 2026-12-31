import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_core/quiz_core.dart';

import '../design_system/design_system.dart';
import '../models/quiz.dart';
import '../providers/quiz_providers.dart';
import 'quiz_option_tile.dart';

/// One question of the running quiz, with its progress, hint and feedback.
class QuizQuestionView extends ConsumerWidget {
  final OscarQuiz session;

  const QuizQuestionView({super.key, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(quizControllerProvider.notifier);
    final question = session.current;
    final answer = session.currentAnswer;
    final total = session.questions.length;
    final number = 'Question ${session.index + 1} of $total';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const ValueKey('quiz_end'),
          tooltip: 'End quiz',
          icon: const Icon(Icons.close),
          onPressed: controller.finish,
        ),
        title: Text(session.daily ? 'Daily five: $number' : number),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: session.answeredCount / total,
            semanticsLabel: 'Quiz progress',
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (answer == null && (session.setup?.timed ?? false))
              _Countdown(
                key: ObjectKey(question),
                seconds: QuizSetup.secondsPerQuestion,
                onTimeout: () => controller.answer(null),
              ),
            Expanded(
              child: ListView(
                // A new key per question starts each one scrolled to the top.
                key: ObjectKey(question),
                padding: const EdgeInsets.all(OscarDesignTokens.space4),
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      question.prompt,
                      key: const ValueKey('quiz_prompt'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: OscarDesignTokens.space4),
                  for (final option in question.options)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: OscarDesignTokens.space3,
                      ),
                      child: QuizOptionTile(
                        key: ValueKey('option_${option.id}'),
                        text: option.label,
                        result: answer == null
                            ? QuizOptionResult.unanswered
                            : question.isCorrect(option.id)
                            ? QuizOptionResult.correct
                            : answer.chosenId == option.id
                            ? QuizOptionResult.incorrect
                            : QuizOptionResult.notChosen,
                        onTap: answer != null
                            ? null
                            : () => controller.answer(option.id),
                      ),
                    ),
                ],
              ),
            ),
            _BottomPanel(session: session, controller: controller),
          ],
        ),
      ),
    );
  }
}

/// The hint before answering; the feedback and next button after.
class _BottomPanel extends StatelessWidget {
  final OscarQuiz session;
  final QuizController controller;

  const _BottomPanel({required this.session, required this.controller});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final question = session.current;
    final answer = session.currentAnswer;

    return Container(
      // Never more than half the screen, so the question stays in view at
      // large text sizes; this scrolls instead.
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.5,
      ),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: OscarDesignTokens.space4,
          vertical: OscarDesignTokens.space3,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (answer != null) ...[
              Semantics(
                liveRegion: true,
                container: true,
                child: Column(
                  key: const ValueKey('quiz_feedback'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(switch (answer.outcome) {
                      AnswerOutcome.correct => 'Correct',
                      AnswerOutcome.hinted => 'Correct, with a hint',
                      AnswerOutcome.wrong when answer.chosenId == null =>
                        'Out of time',
                      AnswerOutcome.wrong => 'Not quite',
                    }, style: text.titleMedium),
                    const SizedBox(height: OscarDesignTokens.space1),
                    Text(question.explanation, style: text.bodyMedium),
                  ],
                ),
              ),
              const SizedBox(height: OscarDesignTokens.space3),
              OscarButton(
                key: const ValueKey('quiz_next'),
                text: session.isLast ? 'See results' : 'Next question',
                isFullWidth: true,
                onPressed: controller.next,
              ),
            ] else if (session.hintShown)
              Semantics(
                liveRegion: true,
                child: Text(
                  question.hint ?? '',
                  key: const ValueKey('quiz_hint_text'),
                  style: text.bodyLarge,
                ),
              )
            else if (question.hint != null)
              TextButton.icon(
                key: const ValueKey('quiz_hint'),
                onPressed: controller.showHint,
                // The theme's gold is too faint for text on white.
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurface,
                ),
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('Show a hint'),
              ),
          ],
        ),
      ),
    );
  }
}

/// A bar that empties over [seconds], then calls [onTimeout].
class _Countdown extends StatefulWidget {
  final int seconds;
  final VoidCallback onTimeout;

  const _Countdown({super.key, required this.seconds, required this.onTimeout});

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
    // A clock, not decoration: by default it would run at 5% of its length
    // when the system turns animations off.
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void initState() {
    super.initState();
    _clock
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.onTimeout();
      })
      ..forward();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _clock,
    builder: (context, _) => LinearProgressIndicator(
      key: const ValueKey('quiz_timer'),
      value: 1 - _clock.value,
      minHeight: 6,
      color: _clock.value > 0.75 ? OscarDesignTokens.warning : null,
      semanticsLabel:
          '${(widget.seconds * (1 - _clock.value)).ceil()} seconds left',
    ),
  );
}
