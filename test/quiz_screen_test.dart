import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/design_system/design_system.dart';
import 'package:oscars/models/oscar_winner.dart';
import 'package:oscars/models/quiz.dart';
import 'package:oscars/providers/oscar_providers.dart';
import 'package:oscars/providers/quiz_providers.dart';
import 'package:oscars/screens/quiz_screen.dart';
import 'package:oscars/services/quiz_generator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeGenerator extends QuizGenerator {
  _FakeGenerator(this.length);

  final int length;

  @override
  List<QuizQuestion> generate(
    List<OscarWinner> records, {
    QuizTopic topic = QuizTopic.mixed,
    int? decade,
    int count = 10,
  }) => [
    for (var i = 0; i < length; i++)
      QuizQuestion(
        categoryLabel: 'Best Picture',
        prompt: 'Prompt $i',
        options: const ['Right', 'Wrong A', 'Wrong B', 'Wrong C'],
        correctIndex: 0,
        explanation: 'Right won.',
      ),
  ];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> pumpQuiz(
    WidgetTester tester, {
    int questions = kQuizLength,
    ThemeData? theme,
  }) async {
    // A small phone, so that overflow fails the test.
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          oscarDataProvider.overrideWith((ref) async => <OscarWinner>[]),
          quizGeneratorProvider.overrideWithValue(_FakeGenerator(questions)),
        ],
        child: MaterialApp(
          theme: theme ?? OscarTheme.lightTheme,
          home: const QuizScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(QuizScreen)));
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('plays through to results and saves the best score', (
    tester,
  ) async {
    await pumpQuiz(tester);
    await tap(tester, 'Start quiz');

    for (var i = 0; i < kQuizLength; i++) {
      expect(find.text('Question ${i + 1} of $kQuizLength'), findsOneWidget);
      await tap(tester, i == 0 ? 'Wrong A' : 'Right');
      expect(
        find.text('${i == 0 ? 'Not quite.' : 'Correct!'} Right won.'),
        findsOneWidget,
      );
      await tap(tester, i == kQuizLength - 1 ? 'See results' : 'Next question');
    }

    expect(find.text('You scored 9 / 10'), findsOneWidget);
    expect(find.text('New best score!'), findsOneWidget);
    expect(
      find.text('Your answer: Wrong A\nCorrect answer: Right'),
      findsOneWidget,
    );

    await tap(tester, 'Change topic');
    expect(find.text('Best score: 9 / 10'), findsOneWidget);
  });

  testWidgets('only the first answer counts', (tester) async {
    final container = await pumpQuiz(tester, theme: OscarTheme.darkTheme);
    await tap(tester, 'Start quiz');
    await tap(tester, 'Wrong A');
    await tap(tester, 'Right');
    container.read(quizProvider.notifier).answer(0);
    await tester.pumpAndSettle();

    expect(container.read(quizProvider).answers, [1]);
    expect(find.text('Score: 0'), findsOneWidget);
  });

  testWidgets('a short quiz does not set a best score', (tester) async {
    await pumpQuiz(tester, questions: 1);
    await tap(tester, 'Start quiz');
    await tap(tester, 'Right');
    await tap(tester, 'See results');

    expect(find.text('You scored 1 / 1'), findsOneWidget);
    expect(find.text('New best score!'), findsNothing);
  });

  testWidgets('explains when there is no data', (tester) async {
    await pumpQuiz(tester, questions: 0);
    await tap(tester, 'Start quiz');
    expect(find.textContaining('No Oscar data is loaded'), findsOneWidget);
  });

  testWidgets('ending a quiz asks for confirmation', (tester) async {
    await pumpQuiz(tester);
    await tap(tester, 'Start quiz');

    await tester.tap(find.byTooltip('End quiz'));
    await tester.pumpAndSettle();
    await tap(tester, 'Keep playing');
    expect(find.text('Question 1 of 10'), findsOneWidget);

    await tester.tap(find.byTooltip('End quiz'));
    await tester.pumpAndSettle();
    await tap(tester, 'End quiz');
    expect(find.text('Start quiz'), findsOneWidget);
  });
}
