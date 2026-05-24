import '../models/box_office_entry.dart';
import '../models/oscar_winner.dart';
import 'box_office_service.dart';
import 'omdb_service_extra.dart';

typedef BoxOfficeEntryByIdLookup = BoxOfficeEntry? Function(int imdbId);
typedef BoxOfficeEntriesByTitleLookup =
    List<BoxOfficeEntry> Function(String title);
typedef OmdbLookupByTitle =
    Future<OmdbExtraInfo?> Function(String title, int year);

class ActorMovieRevenue {
  const ActorMovieRevenue({
    required this.title,
    required this.year,
    this.domestic,
    this.worldwide,
  });

  final String title;
  final int year;
  final int? domestic;
  final int? worldwide;
}

class ActorRevenueLookupResult {
  const ActorRevenueLookupResult({
    required this.totalRevenue,
    required this.totalNominations,
    required this.totalWins,
    required this.movies,
  });

  final int totalRevenue;
  final int totalNominations;
  final int totalWins;
  final List<ActorMovieRevenue> movies;
}

class ActorRevenueService {
  ActorRevenueService({
    BoxOfficeEntryByIdLookup? entryByIdLookup,
    BoxOfficeEntriesByTitleLookup? entriesByTitleLookup,
    OmdbLookupByTitle? omdbLookupByTitle,
  }) : _entryByIdLookup =
           entryByIdLookup ?? BoxOfficeService.instance.getBoxOfficeEntryById,
       _entriesByTitleLookup =
           entriesByTitleLookup ??
           BoxOfficeService.instance.getBoxOfficeEntriesByTitle,
       _omdbLookupByTitle =
           omdbLookupByTitle ?? OmdbServiceExtra.fetchExtraInfoByTitle;

  final BoxOfficeEntryByIdLookup _entryByIdLookup;
  final BoxOfficeEntriesByTitleLookup _entriesByTitleLookup;
  final OmdbLookupByTitle _omdbLookupByTitle;

  Future<ActorRevenueLookupResult> lookupRevenueForPerson(
    String person,
    List<OscarWinner> allWinners,
  ) async {
    final normalizedPerson = person.trim().toLowerCase();
    final matchingRows = allWinners
        .where((winner) => _rowMatchesPerson(winner, normalizedPerson))
        .toList();

    final uniqueMovies = _dedupeMovies(matchingRows);
    final movies = <ActorMovieRevenue>[];
    var totalRevenue = 0;

    for (final movie in uniqueMovies) {
      final entry = await _resolveBoxOfficeEntry(movie);
      movies.add(
        ActorMovieRevenue(
          title: movie.film,
          year: movie.yearFilm,
          domestic: entry?.domestic,
          worldwide: entry?.worldwide,
        ),
      );
      if (entry?.worldwide != null) {
        totalRevenue += entry!.worldwide;
      }
    }

    movies.sort((left, right) {
      final yearComparison = left.year.compareTo(right.year);
      if (yearComparison != 0) {
        return yearComparison;
      }
      return left.title.compareTo(right.title);
    });

    return ActorRevenueLookupResult(
      totalRevenue: totalRevenue,
      totalNominations: matchingRows.length,
      totalWins: matchingRows.where((winner) => winner.winner).length,
      movies: movies,
    );
  }

  bool _rowMatchesPerson(OscarWinner winner, String normalizedPerson) {
    final nomineeMatch = _splitPeople(
      winner.nominee,
    ).contains(normalizedPerson);
    if (nomineeMatch) {
      return true;
    }
    return _splitPeople(winner.name).contains(normalizedPerson);
  }

  List<String> _splitPeople(String rawValue) {
    if (rawValue.isEmpty) {
      return const [];
    }
    return rawValue
        .split('|')
        .map((value) => value.trim().toLowerCase())
        .where((value) => value.isNotEmpty)
        .toList();
  }

  List<OscarWinner> _dedupeMovies(List<OscarWinner> rows) {
    final seen = <String>{};
    return rows.where((row) {
      final key = '${row.film.toLowerCase()}|${row.yearFilm}|${row.filmId}';
      return seen.add(key);
    }).toList();
  }

  Future<BoxOfficeEntry?> _resolveBoxOfficeEntry(OscarWinner movie) async {
    final filmIdMatch = _lookupByImdbId(movie.filmId);
    if (filmIdMatch != null) {
      return filmIdMatch;
    }

    if (movie.filmId.isEmpty) {
      final omdbInfo = await _omdbLookupByTitle(movie.film, movie.yearFilm);
      final omdbMatch = _lookupByImdbId(omdbInfo?.imdbID);
      if (omdbMatch != null) {
        return omdbMatch;
      }
    }

    return _lookupByExactTitle(movie.film);
  }

  BoxOfficeEntry? _lookupByImdbId(String? imdbId) {
    final parsedId = _parseNumericImdbId(imdbId);
    if (parsedId == null) {
      return null;
    }
    return _entryByIdLookup(parsedId);
  }

  BoxOfficeEntry? _lookupByExactTitle(String title) {
    final normalizedTitle = title.trim().toLowerCase();
    if (normalizedTitle.isEmpty) {
      return null;
    }

    final exactMatches = _entriesByTitleLookup(title)
        .where((entry) => entry.title.trim().toLowerCase() == normalizedTitle)
        .toList();

    if (exactMatches.length == 1) {
      return exactMatches.single;
    }

    return null;
  }

  int? _parseNumericImdbId(String? imdbId) {
    if (imdbId == null || imdbId.isEmpty) {
      return null;
    }
    final digits = imdbId.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return null;
    }
    return int.tryParse(digits);
  }
}
