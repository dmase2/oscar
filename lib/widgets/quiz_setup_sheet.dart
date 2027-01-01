import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_system/design_system.dart';
import '../models/quiz.dart';
import '../providers/quiz_providers.dart';
import 'option_chip.dart';

/// Opens the setup sheet with [mode] chosen. Starting a quiz closes it.
Future<void> showQuizSetupSheet(BuildContext context, {QuizMode? mode}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => QuizSetupSheet(initial: QuizSetup(mode: mode)),
    );

/// Kind of question, awards, decade, length and timing for a new quiz.
class QuizSetupSheet extends ConsumerStatefulWidget {
  final QuizSetup initial;

  const QuizSetupSheet({super.key, this.initial = const QuizSetup()});

  @override
  ConsumerState<QuizSetupSheet> createState() => _QuizSetupSheetState();
}

class _QuizSetupSheetState extends ConsumerState<QuizSetupSheet> {
  late QuizSetup _setup = widget.initial;
  String? _problem;

  void _change(QuizSetup setup) => setState(() {
    _setup = setup;
    _problem = null;
  });

  /// Records have no film awards and span every decade, so those choices are
  /// cleared along with their chips.
  void _changeMode(QuizMode? mode) {
    final next = _setup.copyWith(mode: () => mode);
    _change(
      mode == QuizMode.record
          ? next.copyWith(
              topic: () => next.topic == QuizTopic.films ? null : next.topic,
              decade: () => null,
            )
          : next,
    );
  }

  void _start() {
    if (ref.read(quizControllerProvider.notifier).start(_setup)) {
      Navigator.of(context).pop();
    } else {
      // Shown here: a snack bar would be hidden behind the sheet.
      setState(() => _problem = 'No questions fit these choices.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final engine = ref.watch(quizEngineProvider).value;
    if (engine == null) return const SizedBox.shrink();
    final pool = engine.poolFor(_setup).length;
    final records = _setup.mode == QuizMode.record;

    Widget label(String s) => Padding(
      padding: const EdgeInsets.only(
        top: OscarDesignTokens.space4,
        bottom: OscarDesignTokens.space2,
      ),
      child: Semantics(header: true, child: Text(s, style: text.titleSmall)),
    );

    Widget chips(List<Widget> children) => Wrap(
      spacing: OscarDesignTokens.space2,
      runSpacing: OscarDesignTokens.space2,
      children: children,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        OscarDesignTokens.space4,
        0,
        OscarDesignTokens.space4,
        OscarDesignTokens.space6,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('New quiz', style: text.titleLarge),
          label('Questions'),
          chips([
            for (final m in <QuizMode?>[null, ...QuizMode.values])
              OptionChip(
                key: ValueKey('setup_mode_${m?.name ?? 'mixed'}'),
                label: m?.label ?? 'Mixed',
                selected: _setup.mode == m,
                onSelected: () => _changeMode(m),
              ),
          ]),
          label('Awards'),
          chips([
            for (final t in <QuizTopic?>[null, ...QuizTopic.values])
              if (!records || t != QuizTopic.films)
                OptionChip(
                  key: ValueKey('setup_topic_${t?.name ?? 'all'}'),
                  label: t?.label ?? 'All',
                  selected: _setup.topic == t,
                  onSelected: () => _change(_setup.copyWith(topic: () => t)),
                ),
          ]),
          if (!records) ...[
            label('Decade'),
            chips([
              for (final d in <int?>[null, ...engine.decades])
                OptionChip(
                  key: ValueKey('setup_decade_${d ?? 'all'}'),
                  label: d == null ? 'All' : '${d}s',
                  selected: _setup.decade == d,
                  onSelected: () => _change(_setup.copyWith(decade: () => d)),
                ),
            ]),
          ],
          label('Length'),
          chips([
            for (final n in QuizSetup.lengths)
              OptionChip(
                key: ValueKey('setup_length_$n'),
                label: '$n',
                selected: _setup.length == n,
                onSelected: () => _change(_setup.copyWith(length: n)),
              ),
          ]),
          const SizedBox(height: OscarDesignTokens.space2),
          SwitchListTile(
            key: const ValueKey('setup_timed'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Timed'),
            subtitle: const Text(
              '${QuizSetup.secondsPerQuestion} seconds a question',
            ),
            value: _setup.timed,
            onChanged: (v) => _change(_setup.copyWith(timed: v)),
          ),
          if (_problem != null || pool < _setup.length)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: OscarDesignTokens.space2,
              ),
              child: Text(
                _problem ??
                    (pool == 0
                        ? 'No questions fit these choices.'
                        : 'Questions that fit these choices: $pool.'),
                key: const ValueKey('setup_summary'),
              ),
            ),
          const SizedBox(height: OscarDesignTokens.space2),
          OscarButton(
            key: const ValueKey('setup_start'),
            text: 'Start',
            isFullWidth: true,
            onPressed: pool == 0 ? null : _start,
          ),
        ],
      ),
    );
  }
}
