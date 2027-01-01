import '../models/oscar_winner.dart';

/// The one set of rules for counting a person's nominations and wins, shared
/// by the quiz, the Statistics screen and the nominee screens.
///
/// - A shared nomination counts for each person named on it.
/// - Honorary awards never count, nor do nominations the data marks as not
///   official, unless they won.
/// - Sci-tech awards count only when asked for: they aren't competitive.
/// - In the first three ceremonies one nomination could cover several films.
///   The data lists those apart; they count once.

bool isSpecialAward(OscarWinner n) => _classOf(n) == 'special';

bool isSciTechAward(OscarWinner n) => _classOf(n) == 'scitech';

bool isUnofficialNomination(OscarWinner n) =>
    n.note.toUpperCase().contains('NOT AN OFFICIAL NOMINATION');

String _classOf(OscarWinner n) => n.className?.trim().toLowerCase() ?? '';

/// Whether [n] counts toward anyone's totals.
bool isCounted(OscarWinner n, {bool includeSciTech = false}) =>
    !isSpecialAward(n) &&
    (includeSciTech || !isSciTechAward(n)) &&
    (n.winner || !isUnofficialNomination(n));

/// Totals for [rows], which must all belong to one person.
({int nominations, int wins}) countNominations(
  Iterable<OscarWinner> rows, {
  bool includeSciTech = false,
}) {
  final counted = rows
      .where((n) => isCounted(n, includeSciTech: includeSciTech))
      .toList();
  return (
    nominations: _distinct(counted),
    wins: _distinct(counted.where((n) => n.winner)),
  );
}

int _distinct(Iterable<OscarWinner> rows) {
  final early = <(int, String)>{};
  return rows
      .where((n) => !_isEarly(n) || early.add((n.ceremony, n.canonCategory)))
      .length;
}

bool _isEarly(OscarWinner n) => n.ceremony <= 3;

/// Every person named in [rows], with what counts for them. Studios,
/// countries and unknown nominees are left out.
List<PersonTally> tallyPeople(
  Iterable<OscarWinner> rows, {
  bool includeSciTech = false,
}) {
  final tallies = <String, PersonTally>{};
  for (final n in rows) {
    if (!isCounted(n, includeSciTech: includeSciTech)) continue;
    final names = n.nominee.split('|');
    final ids = n.nomineeId.split('|');
    // A name can't be matched to its id, so nobody can be credited.
    if (names.length != ids.length) continue;
    for (final (i, cell) in ids.indexed) {
      // One credit can stand for two people, as “Roderick Jaynes” does.
      final people = cell.split(',').map((id) => id.trim()).toList();
      for (final id in people.where((id) => id.startsWith('nm'))) {
        (tallies[id] ??= PersonTally._(
          id,
        ))._add(n, people.length == 1 ? names[i].trim() : null);
      }
    }
  }
  return tallies.values.toList();
}

/// One person's counted nominations.
class PersonTally {
  PersonTally._(this.id);

  /// Their IMDb id.
  final String id;

  final _rows = <OscarWinner>[];
  final _nameCounts = <String, int>{};
  bool _sharesAlias = false;

  void _add(OscarWinner row, String? name) {
    // The data can name one person twice on a nomination.
    if (_rows.isNotEmpty && identical(_rows.last, row)) return;
    _rows.add(row);
    if (name == null) {
      _sharesAlias = true;
    } else {
      _nameCounts[name] = (_nameCounts[name] ?? 0) + 1;
    }
  }

  /// The name they were most often nominated under, the latest if tied.
  /// Empty when only an alias is known.
  late final String name = _nameCounts.entries
      .fold(
        const MapEntry('', 0),
        (best, e) => e.value >= best.value ? e : best,
      )
      .key;

  late final int nominations = _distinct(_rows);
  late final int wins = _distinct(_rows.where((n) => n.winner));

  /// The most nominations any source could give them.
  int get maxNominations => _rows.length;
  int get maxWins => _rows.where((n) => n.winner).length;

  /// Whether sources could differ: a credit stood for several people, one
  /// early nomination covered several films, or a winner had no official
  /// nomination.
  bool get hasDoubtfulNominations =>
      _sharesAlias ||
      nominations != maxNominations ||
      _rows.any(isUnofficialNomination);
  bool get hasDoubtfulWins => _sharesAlias || wins != maxWins;

  List<String> get films => _filmsOf(_rows);
  List<String> get winningFilms => _filmsOf(_rows.where((n) => n.winner));

  static List<String> _filmsOf(Iterable<OscarWinner> rows) => {
    for (final n in rows)
      if (n.film.trim().isNotEmpty) n.film.trim(),
  }.toList();
}
