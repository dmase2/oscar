import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/models/oscar_winner.dart';
import 'package:oscars/models/quiz.dart';
import 'package:oscars/screens/statistics_screen.dart';
import 'package:oscars/services/build_oscar_winner.dart';
import 'package:oscars/services/nomination_tally.dart';
import 'package:oscars/services/nominee_nominations_service.dart';
import 'package:oscars/services/quiz_engine.dart';

void main() {
  late List<OscarWinner> data;

  setUpAll(() async {
    data = await OscarWinnerFromNomineeCsvService.loadOscarWinnersFromCsvString(
      await File('assets/data/oscar_nominee.csv').readAsString(),
      saveNominees: false,
    );
  });

  test('the quiz, statistics and person lookup agree', () {
    final people = {for (final p in tallyPeople(data)) p.id: p};
    for (final r in QuizEngine(data).records) {
      if (r.scope != RecordScope.overall) continue;
      final p = people[r.holder.id]!;
      final lookup = NomineeNominationsService.getNomineeNominations(
        data,
        r.holder.id,
      );
      final wins = r.measure == RecordMeasure.wins;
      expect(wins ? p.wins : p.nominations, r.holder.count, reason: p.name);
      expect((lookup.nominations, lookup.wins), (p.nominations, p.wins));
    }
  });

  test('one early nomination for several films counts once', () {
    // Listed as three wins in 1929; she was nominated again in 1938.
    final gaynor = tallyPeople(
      data,
    ).firstWhere((p) => p.name == 'Janet Gaynor');
    expect((gaynor.nominations, gaynor.wins), (2, 1));
  });

  Future<void> open(WidgetTester tester, String filter) async {
    tester.view
      ..physicalSize = const Size(600, 3000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(home: StatisticsScreen(nominations: data)),
      ),
    );
    await tester.pumpAndSettle();
    final dropdown = tester.widget<DropdownButton<String?>>(
      find.byType(DropdownButton<String?>),
    );
    dropdown.onChanged!(filter);
    await tester.pumpAndSettle();
  }

  // It counted each team of co-nominees apart: Edith Head had 22 and 4. It
  // also ranked studios, and an unknown "?" nominee.
  testWidgets('overall totals credit shared nominations to each person', (
    tester,
  ) async {
    await open(tester, 'ALL_OSCARS');
    expect(find.text('Walt Disney: 59 nominations'), findsOneWidget);
    expect(find.text('Edith Head: 35 nominations'), findsOneWidget);
    expect(find.text('Edith Head: 8 wins'), findsOneWidget);
    expect(find.textContaining('Metro-Goldwyn-Mayer'), findsNothing);
    expect(find.textContaining('|'), findsNothing);
  });

  testWidgets('a sci-tech category still lists its winners', (tester) async {
    await open(tester, 'SCIENTIFIC OR TECHNICAL AWARD (Class II)');
    expect(find.textContaining('wins'), findsWidgets);
  });

  testWidgets('says when a category names no people', (tester) async {
    await open(tester, 'HONORARY AWARD');
    expect(find.textContaining('No people are nominated'), findsOneWidget);
  });
}
