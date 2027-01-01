import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oscars/models/box_office_entry.dart';
import 'package:oscars/objectbox.g.dart';
import 'package:oscars/services/box_office_service.dart';
import 'package:oscars/services/boxofficemojo_scraper.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Markup as served on 2026-12-31.
String _total(String label, String value) =>
    '<div class="mojo-hero-total"><span class="mojo-hero-total-label">$label'
    '</span> <span class="money mojo-hero-total-value">$value</span></div>';

String _film(
  int id,
  String title, {
  String domestic = r'$100',
  String international = r'$200',
  String worldwide = r'$300',
}) =>
    '<h1>$title (2026)</h1><a href="/title/tt$id/?ref_=x">Summary</a>'
    '<a href="/title/tt9999999/">Similar film</a>'
    '${_total('Worldwide (all releases)', worldwide)}'
    '${_total('Domestic (<span>1%</span>)', domestic)}'
    '${_total('International (<span>99%</span>)', international)}'
    // The old reader took this row, for the original release only.
    '<table><tr><th>Release Group</th><th>Domestic</th><th>International</th>'
    '<th>Worldwide</th></tr><tr><td>Original Release</td><td>\$1</td>'
    '<td>\$2</td><td>\$3</td></tr></table>';

String _year(Map<int, String> films) =>
    '<a href="/releasegroup/gr99/">Not in the list</a><table>'
    '${[for (final MapEntry(key: id, value: title) in films.entries) '<tr><td><a href="/releasegroup/gr$id/?ref_=bo">$title</a></td></tr>'].join()}'
    '</table>';

void main() {
  test('reads all-time totals, not the first release', () {
    final film = BoxOfficeMojoScraper.parseFilm(
      html_parser.parse(
        _film(
          4154796,
          'Avengers: Endgame',
          domestic: r'$898,471,864',
          international: r'$2,044,306,288',
          worldwide: r'$2,942,778,152',
        ),
      ),
    )!;
    expect(film.imdbId, 4154796);
    expect(film.title, 'Avengers: Endgame');
    expect(film.domestic, 898471864);
    expect(film.international, 2044306288);
    expect(film.worldwide, 2942778152);
  });

  test('a film with no domestic release has zero, not a failure', () {
    final film = BoxOfficeMojoScraper.parseFilm(
      html_parser.parse(
        _film(1, 'Abroad', domestic: '–', international: r'$300'),
      ),
    )!;
    expect((film.domestic, film.international, film.worldwide), (0, 300, 300));
  });

  group('sync', () {
    late Directory dir;
    late Store store;
    late Box<BoxOfficeEntry> box;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      dir = await Directory.systemTemp.createTemp('oscars_mojo_test_');
      store = await openStore(directory: dir.path);
      box = store.box<BoxOfficeEntry>();
    });
    tearDown(() async {
      store.close();
      await dir.delete(recursive: true);
    });

    /// [pages] by path; any other path is a server error.
    Future<BoxOfficeMojoUpdateResult> sync(
      Map<String, String> pages, {
      int yearsBack = 1,
      bool Function()? shouldCancel,
    }) => BoxOfficeService.instance.updateBoxOfficeDataFromMojo(
      yearsBack: yearsBack,
      initialBackoff: Duration.zero,
      shouldCancel: shouldCancel,
      box: box,
      now: DateTime(2026, 12, 31),
      client: MockClient((request) async {
        final body = pages[request.url.path];
        return body == null
            ? http.Response('', 503)
            : http.Response(
                body,
                200,
                headers: {'content-type': 'text/html; charset=utf-8'},
              );
      }),
    );

    // A list under 200 films, or one film that failed, cancelled everything.
    test('saves the rest when one film fails, and logs it', () async {
      box.put(
        BoxOfficeEntry(
          id: 1,
          title: 'Known',
          domestic: 5,
          international: 5,
          worldwide: 10,
          url: 'kept',
        ),
      );
      final result = await sync({
        '/year/world/2026/': _year({
          1: 'Known 2026 Re-release',
          2: 'New',
          3: 'Broken',
          4: 'One/Two Double Bill',
        }),
        '/releasegroup/gr1/': _film(1, 'Known'),
        '/releasegroup/gr2/': _film(2, 'New'),
        '/releasegroup/gr4/': '<h1>One/Two</h1><a href="/title/tt7/">One</a>',
      });

      expect(result.abortReason, isNull);
      expect((result.processed, result.updated, result.failed), (4, 2, 1));
      final known = box.get(1)!;
      expect((known.title, known.url, known.worldwide), ('Known', 'kept', 300));
      expect(box.get(2)!.title, 'New');
      expect(box.get(7), isNull);
      expect(
        await BoxOfficeService.getLastMojoFailureAuditJson(),
        contains('Broken'),
      );
      expect(await BoxOfficeService.getDbMojoUpdatedAt(), isNotNull);
    });

    test('a year with no films yet does not stop the others', () async {
      final result = await sync({
        '/year/world/2025/': _year({1: 'Film'}),
        '/year/world/2026/': _year({}),
        '/releasegroup/gr1/': _film(1, 'Film'),
      }, yearsBack: 2);
      expect((result.abortReason, result.updated), (null, 1));
    });

    test('says why when the list will not load', () async {
      final result = await sync({});
      expect(result.abortReason, contains('Could not load the 2026 list'));
      expect(await BoxOfficeService.getDbMojoUpdatedAt(), isNull);
    });

    test('cancelling keeps what was saved', () async {
      final result = await sync({
        '/year/world/2026/': _year({for (var i = 1; i <= 20; i++) i: 'F$i'}),
        for (var i = 1; i <= 20; i++) '/releasegroup/gr$i/': _film(i, 'F$i'),
      }, shouldCancel: () => box.count() >= 3);
      expect(result.cancelled, isTrue);
      expect(box.count(), inInclusiveRange(3, 7));
      expect(result.processed, box.count());
    });
  });
}
