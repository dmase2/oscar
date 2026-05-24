import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/models/box_office_entry.dart';
import 'package:oscars/models/oscar_winner.dart';
import 'package:oscars/services/actor_revenue_service.dart';
import 'package:oscars/services/omdb_service_extra.dart';

void main() {
  OscarWinner buildWinner({
    required String film,
    required int year,
    required String filmId,
    required String nominee,
    String name = '',
    bool winner = false,
  }) {
    return OscarWinner(
      yearFilm: year,
      yearCeremony: year + 1,
      ceremony: 1,
      category: 'Best Picture',
      canonCategory: 'BEST PICTURE',
      name: name,
      film: film,
      filmId: filmId,
      nominee: nominee,
      nomineeId: 'nm1234567',
      winner: winner,
      detail: '',
      note: '',
      citation: '',
    );
  }

  BoxOfficeEntry buildEntry({
    required int id,
    required String title,
    required int domestic,
    required int worldwide,
  }) {
    return BoxOfficeEntry(
      id: id,
      title: title,
      domestic: domestic,
      international: worldwide - domestic,
      worldwide: worldwide,
      url: 'https://example.com/$id',
    );
  }

  test(
    'uses local box office entries and deduplicates repeated films',
    () async {
      final entriesById = <int, BoxOfficeEntry>{
        133093: buildEntry(
          id: 133093,
          title: 'The Matrix',
          domestic: 171479930,
          worldwide: 467222728,
        ),
        111257: buildEntry(
          id: 111257,
          title: 'Speed',
          domestic: 121248145,
          worldwide: 350448145,
        ),
      };

      final service = ActorRevenueService(
        entryByIdLookup: (imdbId) => entriesById[imdbId],
        entriesByTitleLookup: (_) => const [],
        omdbLookupByTitle: (_, _) async => null,
      );

      final result = await service.lookupRevenueForPerson('Keanu Reeves', [
        buildWinner(
          film: 'The Matrix',
          year: 1999,
          filmId: 'tt0133093',
          nominee: 'Keanu Reeves',
        ),
        buildWinner(
          film: 'The Matrix',
          year: 1999,
          filmId: 'tt0133093',
          nominee: 'Carrie-Anne Moss',
          name: 'Keanu Reeves',
          winner: true,
        ),
        buildWinner(
          film: 'Speed',
          year: 1994,
          filmId: 'tt0111257',
          nominee: 'Keanu Reeves',
        ),
      ]);

      expect(result.totalNominations, 3);
      expect(result.totalWins, 1);
      expect(result.totalRevenue, 817670873);
      expect(result.movies.length, 2);
      expect(result.movies[0].title, 'Speed');
      expect(result.movies[0].worldwide, 350448145);
      expect(result.movies[1].title, 'The Matrix');
      expect(result.movies[1].worldwide, 467222728);
    },
  );

  test('falls back to OMDb title lookup when film id is missing', () async {
    final entriesById = <int, BoxOfficeEntry>{
      1895587: buildEntry(
        id: 1895587,
        title: 'Spotlight',
        domestic: 45055776,
        worldwide: 98690254,
      ),
    };
    var omdbLookups = 0;

    final service = ActorRevenueService(
      entryByIdLookup: (imdbId) => entriesById[imdbId],
      entriesByTitleLookup: (_) => const [],
      omdbLookupByTitle: (title, year) async {
        omdbLookups++;
        expect(title, 'Spotlight');
        expect(year, 2015);
        return OmdbExtraInfo(imdbID: 'tt1895587');
      },
    );

    final result = await service.lookupRevenueForPerson('Rachel McAdams', [
      buildWinner(
        film: 'Spotlight',
        year: 2015,
        filmId: '',
        nominee: 'Rachel McAdams',
      ),
    ]);

    expect(omdbLookups, 1);
    expect(result.totalRevenue, 98690254);
    expect(result.movies.single.worldwide, 98690254);
  });

  test('does not guess when title-only lookup is ambiguous', () async {
    final service = ActorRevenueService(
      entryByIdLookup: (_) => null,
      entriesByTitleLookup: (_) => [
        buildEntry(
          id: 3717248,
          title: 'Crash',
          domestic: 54557348,
          worldwide: 98410061,
        ),
        buildEntry(
          id: 2345737,
          title: 'Crash',
          domestic: 30470,
          worldwide: 392928,
        ),
      ],
      omdbLookupByTitle: (_, _) async => null,
    );

    final result = await service.lookupRevenueForPerson('Sandra Bullock', [
      buildWinner(
        film: 'Crash',
        year: 2004,
        filmId: '',
        nominee: 'Sandra Bullock',
      ),
    ]);

    expect(result.totalRevenue, 0);
    expect(result.movies.single.domestic, isNull);
    expect(result.movies.single.worldwide, isNull);
  });
}
