import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

/// A film on a Box Office Mojo yearly list.
typedef MojoListing = ({String title, String url});

/// A film's all-time totals, over every release.
typedef MojoFilm = ({
  /// The numeric part of its IMDb id.
  int imdbId,
  String title,
  int domestic,
  int international,
  int worldwide,
});

/// A page that didn't load, or that no longer looks as expected.
class BoxOfficeMojoException implements Exception {
  const BoxOfficeMojoException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reads box office figures from Box Office Mojo's pages.
class BoxOfficeMojoScraper {
  BoxOfficeMojoScraper(this._client);

  final http.Client _client;

  static const Duration _timeout = Duration(seconds: 20);
  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/58.0.3029.110 Safari/537.3',
  };

  Future<Document> _load(String url) async {
    final response = await _client
        .get(Uri.parse(url), headers: _headers)
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw BoxOfficeMojoException(
        'Box Office Mojo answered with error ${response.statusCode}',
      );
    }
    return html_parser.parse(response.body);
  }

  /// The top worldwide releases of [year], at most 200. Empty when none are
  /// listed, as at the start of a year.
  Future<List<MojoListing>> fetchYear(int year) async =>
      parseYear(await _load('https://www.boxofficemojo.com/year/world/$year/'));

  /// The film at [url], or null when the page isn't about a single film, as
  /// for a double bill.
  Future<MojoFilm?> fetchFilm(String url) async => parseFilm(await _load(url));

  static List<MojoListing> parseYear(Document page) => [
    for (final link in page.querySelectorAll('table td a[href]'))
      if (RegExp(r'^/releasegroup/gr\d+/').firstMatch(link.attributes['href']!)
          case final match?)
        (
          title: link.text.trim(),
          // Without the tracking parameters that follow.
          url: 'https://www.boxofficemojo.com${match.group(0)}',
        ),
  ];

  /// Reads the totals at the top of a page. The tables below them cover one
  /// release each, so a re-released film's are too low.
  static MojoFilm? parseFilm(Document page) {
    int? domestic;
    int? international;
    int? worldwide;
    for (final total in page.querySelectorAll('.mojo-hero-total')) {
      final label = total
          .querySelector('.mojo-hero-total-label')
          ?.text
          .trim()
          .toLowerCase();
      final value = _money(
        total.querySelector('.mojo-hero-total-value')?.text ?? '',
      );
      if (label == null) continue;
      if (label.startsWith('worldwide')) worldwide = value;
      if (label.startsWith('domestic')) domestic = value;
      if (label.startsWith('international')) international = value;
    }

    // The page's own film is linked before any related ones.
    final imdbId = page
        .querySelectorAll('a[href]')
        .map(
          (a) => RegExp(r'/title/tt(\d+)/').firstMatch(a.attributes['href']!),
        )
        .nonNulls
        .firstOrNull
        ?.group(1);
    if (worldwide == null || worldwide == 0 || imdbId == null) return null;

    final heading = page.querySelector('h1')?.text.trim() ?? '';
    return (
      imdbId: int.parse(imdbId),
      title: heading.replaceFirst(RegExp(r'\s*\(\d{4}\)$'), ''),
      domestic: domestic ?? 0,
      international:
          international ?? (worldwide - (domestic ?? 0)).clamp(0, worldwide),
      worldwide: worldwide,
    );
  }

  /// 0 for a dash, which stands for no figure.
  static int _money(String text) =>
      int.tryParse(text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
}
