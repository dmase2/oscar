import '../models/oscar_winner.dart';
import '../models/quiz.dart';
import 'nomination_tally.dart';

/// Finds the people with the most nominations and wins, for quiz questions,
/// counted by the rules in `nomination_tally.dart`.
///
/// Anyone whose total is open to doubt is left out, since a question needs
/// one right answer.
List<OscarRecord> findOscarRecords(List<OscarWinner> nominations) {
  final counted = [
    for (final n in nominations)
      // Without a class, honorary awards can't be told apart.
      if ((n.className ?? '').trim().isNotEmpty && isCounted(n)) n,
  ];
  if (counted.isEmpty) return const [];
  final through = counted
      .map((n) => n.ceremony)
      .reduce((a, b) => a > b ? a : b);
  final sharedNames = _sharedNames(counted);

  final records = <OscarRecord>[];
  for (final scope in RecordScope.values) {
    final people = tallyPeople(counted.where((n) => _inScope(scope, n)));
    for (final measure in RecordMeasure.values) {
      records.addAll(_leaders(scope, measure, people, sharedNames, through));
    }
  }
  return records;
}

/// How many leaders to ask about for each scope and measure; more if tied.
const int _leaderCount = 10;

List<OscarRecord> _leaders(
  RecordScope scope,
  RecordMeasure measure,
  List<PersonTally> people,
  Set<String> sharedNames,
  int through,
) {
  final wins = measure == RecordMeasure.wins;
  final sure =
      [
        for (final p in people)
          if (p.name.isNotEmpty &&
              !(wins ? p.hasDoubtfulWins : p.hasDoubtfulNominations) &&
              !sharedNames.contains(p.name) &&
              (wins ? p.wins : p.nominations) > 0)
            RecordHolder(
              id: p.id,
              name: p.name,
              count: wins ? p.wins : p.nominations,
              films: wins ? p.winningFilms : p.films,
            ),
      ]..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : a.id.compareTo(b.id);
      });
  if (sure.isEmpty) return const [];

  final cutoff =
      sure[sure.length < _leaderCount ? sure.length - 1 : _leaderCount - 1]
          .count;
  // Counts everyone, doubtful or not, so “the most ever” is never claimed
  // for someone who may have been beaten or matched.
  final top = sure.first;
  final topIsAlone = people.every(
    (p) => p.id == top.id || (wins ? p.maxWins : p.maxNominations) < top.count,
  );
  return [
    for (final h in sure)
      // One win or nomination is no record.
      if (h.count >= cutoff && h.count > 1)
        OscarRecord(
          scope: scope,
          measure: measure,
          holder: h,
          holdsRecord: topIsAlone && h.id == top.id,
          fewer: [
            for (final other in sure)
              if (other.count < h.count) other,
          ],
          throughCeremony: through,
        ),
  ];
}

bool _inScope(RecordScope scope, OscarWinner n) => switch (scope) {
  RecordScope.overall => true,
  RecordScope.acting => n.className?.trim().toLowerCase() == 'acting',
  _ => n.canonCategory == scope.award!.canonCategory,
};

/// Names found under more than one id: different people, or one person
/// whose total is split. Either way a question naming them is unsafe.
Set<String> _sharedNames(List<OscarWinner> nominations) {
  final idOf = <String, String>{};
  final shared = <String>{};
  for (final n in nominations) {
    final names = n.nominee.split('|');
    final ids = n.nomineeId.split('|');
    if (names.length != ids.length) continue;
    for (final (i, raw) in names.indexed) {
      final name = raw.trim();
      final id = ids[i].trim();
      if (id.startsWith('nm') && idOf.putIfAbsent(name, () => id) != id) {
        shared.add(name);
      }
    }
  }
  return shared;
}
