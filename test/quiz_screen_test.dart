import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/design_system/design_system.dart';
import 'package:oscars/models/oscar_winner.dart';
import 'package:oscars/models/quiz.dart';
import 'package:oscars/providers/oscar_providers.dart';
import 'package:oscars/providers/quiz_providers.dart';
import 'package:oscars/repositories/quiz_progress_store.dart';
import 'package:oscars/screens/quiz_screen.dart';
import 'package:quiz_core/quiz_core.dart';

class _FakeStore implements QuizProgressStore {
  _FakeStore({this.failing = false});

  final bool failing;
  final log = <AnswerEvent>[];
  final runs = <QuizRun>[];
  final _byId = <String, SubjectMastery>{};
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<MasteryBook> watchMastery() async* {
    yield MasteryBook(_byId.values);
    yield* _changes.stream.map((_) => MasteryBook(_byId.values));
  }

  @override
  Stream<List<QuizRun>> watchRuns() async* {
    yield [...runs];
    yield* _changes.stream.map((_) => [...runs]);
  }

  @override
  Future<void> recordAnswer(AnswerEvent event) async {
    if (failing) throw StateError('disk full');
    log.add(event);
    final id = event.subjectId;
    _byId[id] = (_byId[id] ?? SubjectMastery(subjectId: id)).after(
      event.outcome,
      event.at,
    );
    _changes.add(null);
  }

  @override
  Future<void> recordRun(QuizRun run) async {
    runs.add(run);
    _changes.add(null);
  }
}

/// Twelve Best Actor contests from 1990, five nominees each.
final _records = [
  for (var i = 0; i < 12; i++)
    for (final letter in ['A', 'B', 'C', 'D', 'E'])
      OscarWinner(
        yearFilm: 1990 + i,
        yearCeremony: 1991 + i,
        ceremony: 63 + i,
        category: 'ACTOR IN A LEADING ROLE',
        canonCategory: 'ACTOR IN A LEADING ROLE',
        name: 'Actor $letter$i',
        film: 'Film $letter$i',
        filmId: 'tt$letter$i',
        nominee: 'Actor $letter$i',
        nomineeId: 'nm$letter$i',
        winner: letter == 'A',
        detail: '',
        note: '',
        citation: '',
      ),
];

void main() {
  late ProviderContainer container;

  OscarQuiz session() => container.read(quizControllerProvider)!;

  Future<void> open(
    WidgetTester tester,
    _FakeStore store, {
    List<OscarWinner>? records,
    ThemeData? theme,
  }) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (_) async => null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    // A small phone, so that overflow fails the test.
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [
        oscarDataProvider.overrideWith((ref) async => records ?? _records),
        quizStoreProvider.overrideWithValue(store),
        quizRandomProvider.overrideWithValue(Random(1)),
        quizClockProvider.overrideWithValue(() => DateTime(2026, 12, 31, 9)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: theme ?? OscarTheme.lightTheme,
          home: const QuizScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    // Lists build only what is near the screen.
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        100,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> answer(WidgetTester tester, {required bool right}) async {
    final q = session().current;
    final option = q.options.firstWhere((o) => q.isCorrect(o.id) == right);
    await tapKey(tester, 'option_${option.id}');
  }

  testWidgets('the daily five plays through, and saves as it goes', (
    tester,
  ) async {
    final store = _FakeStore();
    await open(tester, store);
    await tapKey(tester, 'daily_start');
    expect(find.text('Daily five: Question 1 of 5'), findsOneWidget);

    await answer(tester, right: false);
    expect(find.text('Not quite'), findsOneWidget);
    expect(store.log.single.deck, 'oscars');
    final missed = session().current.subjectId;
    await tapKey(tester, 'quiz_next');
    for (var i = 1; i < 5; i++) {
      await answer(tester, right: true);
      expect(find.text('Correct'), findsOneWidget);
      await tapKey(tester, 'quiz_next');
    }

    expect(find.text('4 of 5 correct'), findsOneWidget);
    expect(store.log, hasLength(5));
    expect(store.runs.single.daily, isTrue);
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('review_$missed')),
      100,
      scrollable: find.byType(Scrollable).first,
    );

    await tapKey(tester, 'results_done');
    expect(find.text('Daily five: done for today'), findsOneWidget);
  });

  testWidgets('a chosen quiz uses its setup, and misses can be practiced', (
    tester,
  ) async {
    await open(tester, _FakeStore(), theme: OscarTheme.darkTheme);
    await tapKey(tester, 'mode_film');
    await tapKey(tester, 'setup_length_5');
    await tapKey(tester, 'setup_start');
    expect(session().questions, hasLength(5));
    expect(session().questions.map((q) => q.skill).toSet(), {'film'});

    await answer(tester, right: false);
    final missed = session().current.subjectId;
    await tapKey(tester, 'quiz_end');
    expect(find.text('Ended after 1 of 5 questions.'), findsOneWidget);

    await tapKey(tester, 'results_practice');
    expect(session().questions.single.subjectId, missed);
  });

  testWidgets('a hinted answer is right but does not raise mastery', (
    tester,
  ) async {
    final store = _FakeStore();
    await open(tester, store);
    await tapKey(tester, 'daily_start');
    await tapKey(tester, 'quiz_hint');
    expect(find.byKey(const ValueKey('quiz_hint_text')), findsOneWidget);
    await answer(tester, right: true);
    expect(find.text('Correct, with a hint'), findsOneWidget);
    expect(store.log.single.outcome, AnswerOutcome.hinted);
  });

  testWidgets('a double tap answers once', (tester) async {
    final store = _FakeStore();
    await open(tester, store);
    await tapKey(tester, 'daily_start');
    final options = session().current.options;
    final controller = container.read(quizControllerProvider.notifier);
    await Future.wait([
      controller.answer(options[0].id),
      controller.answer(options[1].id),
    ]);
    await tester.pumpAndSettle();
    expect(store.log, hasLength(1));
    expect(session().currentAnswer!.chosenId, options[0].id);
  });

  testWidgets('a timed question runs out', (tester) async {
    await open(tester, _FakeStore());
    container
        .read(quizControllerProvider.notifier)
        .start(const QuizSetup(timed: true));
    await tester.pump();
    await tester.pump(const Duration(seconds: 19));
    expect(session().currentAnswer, isNull);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Out of time'), findsOneWidget);
  });

  testWidgets('says when progress could not be saved', (tester) async {
    await open(tester, _FakeStore(failing: true));
    await tapKey(tester, 'daily_start');
    await answer(tester, right: true);
    await tapKey(tester, 'quiz_end');
    expect(find.byKey(const ValueKey('results_save_failed')), findsOneWidget);
  });

  testWidgets('a record quiz skips the decade, and plays to its results', (
    tester,
  ) async {
    await open(
      tester,
      _FakeStore(),
      records: [
        // Person 0 has one nomination, person 5 has six.
        for (var person = 0; person < 6; person++)
          for (var i = 0; i <= person; i++)
            OscarWinner(
              yearFilm: 1990 + i,
              yearCeremony: 1991 + i,
              ceremony: 63 + i,
              className: 'Acting',
              category: 'ACTOR IN A LEADING ROLE',
              canonCategory: 'ACTOR IN A LEADING ROLE',
              name: 'Person $person',
              film: 'Film $person$i',
              filmId: 'tt$person$i',
              nominee: 'Person $person',
              nomineeId: 'nm$person',
              winner: person == 5,
              detail: '',
              note: '',
              citation: '',
            ),
      ],
    );
    await tapKey(tester, 'mode_winner');
    await tapKey(tester, 'setup_topic_films');
    await tapKey(tester, 'setup_decade_1990');
    await tapKey(tester, 'setup_mode_record');
    expect(find.text('Decade'), findsNothing);
    expect(find.byKey(const ValueKey('setup_topic_films')), findsNothing);
    await tapKey(tester, 'setup_length_5');
    await tapKey(tester, 'setup_start');
    expect(session().questions.map((q) => q.skill).toSet(), {'record'});

    await answer(tester, right: false);
    final missed = session().current.subjectId;
    await tapKey(tester, 'quiz_end');
    final row = find.byKey(ValueKey('review_$missed'));
    await tester.scrollUntilVisible(
      row,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(of: row, matching: find.textContaining('nominations')),
      findsOneWidget,
    );
  });

  testWidgets('statistics show the streak, accuracy and mastery', (
    tester,
  ) async {
    final store = _FakeStore();
    store.runs.addAll([
      QuizRun(
        finishedAt: DateTime(2026, 12, 29),
        correct: 4,
        total: 5,
        daily: true,
      ),
      QuizRun(
        finishedAt: DateTime(2026, 12, 30),
        skill: 'film',
        correct: 1,
        total: 10,
      ),
    ]);
    for (var i = 0; i < 4; i++) {
      await store.recordAnswer(
        AnswerEvent(
          id: '$i',
          deck: quizDeck,
          subjectId: 'bestActor-63',
          skill: 'winner',
          outcome: AnswerOutcome.correct,
          at: DateTime(2026, 12, 30),
        ),
      );
    }
    await open(tester, store, theme: OscarTheme.darkTheme);
    await tapKey(tester, 'quiz_stats');

    expect(find.text('2 days in a row'), findsOneWidget);
    expect(
      find.text('Best: 2 days · Play today to keep it going'),
      findsOneWidget,
    );
    expect(
      find.text('2 quizzes · 15 answered · 33% right · 1 daily five'),
      findsOneWidget,
    );
    expect(find.text('1 of 10 right'), findsOneWidget);
    expect(find.text('4 of 5 right'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('1 mastered, 0 familiar, 0 learning of 12'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
  });

  testWidgets('statistics before any quiz', (tester) async {
    await open(tester, _FakeStore());
    await tapKey(tester, 'quiz_stats');
    expect(find.text('No streak yet'), findsOneWidget);
    expect(find.text('No quizzes finished yet.'), findsOneWidget);
  });

  testWidgets('explains when there is no data', (tester) async {
    await open(tester, _FakeStore(), records: []);
    expect(find.textContaining('No Oscar data is loaded'), findsOneWidget);
  });
}
