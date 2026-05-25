import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

import '../models/box_office_entry.dart';

class BoxOfficeMojoScraper {
  static Map<String, String> get _headers => {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/58.0.3029.110 Safari/537.3',
  };

  static int _parseMoney(String? raw) {
    if (raw == null) {
      return 0;
    }
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? 0 : int.parse(digits);
  }

  static String _moneyTokenToValue(String? token) {
    if (token == null) {
      return r'$0';
    }

    final normalized = token.trim();
    if (normalized.isEmpty ||
        normalized == '-' ||
        normalized == '–' ||
        normalized == '—') {
      return r'$0';
    }

    final match = RegExp(r'\$[\d,]+').firstMatch(normalized);
    if (match == null) {
      return r'$0';
    }

    final value = _parseMoney(match.group(0));
    return _intToMoney(value);
  }

  static String _intToMoney(int value) {
    final digits = value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return '\$$digits';
  }

  static ({String domestic, String international, String worldwide})
  _normalizeGrosses({
    required String domestic,
    required String international,
    required String worldwide,
  }) {
    final domesticValue = _parseMoney(domestic);
    var internationalValue = _parseMoney(international);
    var worldwideValue = _parseMoney(worldwide);

    if (domesticValue > 0 && internationalValue == 0 && worldwideValue == 0) {
      worldwideValue = domesticValue;
    }

    if (worldwideValue > 0 && domesticValue > 0) {
      final correctedInternational = worldwideValue - domesticValue;
      if (correctedInternational >= 0 &&
          correctedInternational != internationalValue) {
        internationalValue = correctedInternational;
      }
    }

    return (
      domestic: _intToMoney(domesticValue),
      international: _intToMoney(internationalValue),
      worldwide: _intToMoney(worldwideValue),
    );
  }

  static Map<String, String>? _extractLabeledGrosses(dynamic document) {
    String? domestic;
    String? international;
    String? worldwide;

    for (final div in document.querySelectorAll(
      'div.a-section.a-spacing-none',
    )) {
      final text = div.text.replaceAll(RegExp(r'\s+'), ' ').trim();

      if (text.startsWith('Domestic (')) {
        domestic = _moneyTokenToValue(text);
      } else if (text.startsWith('International (')) {
        international = _moneyTokenToValue(text);
      } else if (text.startsWith('Worldwide')) {
        worldwide = _moneyTokenToValue(text);
      }
    }

    if (domestic != null && international != null && worldwide != null) {
      return {
        'domestic': domestic,
        'international': international,
        'worldwide': worldwide,
      };
    }

    for (final div in document.querySelectorAll(
      'div.a-section.a-spacing-none',
    )) {
      final text = div.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (!text.contains('Grosses Domestic') || !text.contains('Worldwide')) {
        continue;
      }

      final domesticMatch = RegExp(
        r'Domestic\s*\([^)]+\)\s*(\$[\d,]+|[-–—])',
      ).firstMatch(text);
      final internationalMatch = RegExp(
        r'International\s*\([^)]+\)\s*(\$[\d,]+|[-–—])',
      ).firstMatch(text);
      final worldwideMatch = RegExp(
        r'Worldwide\s*(\$[\d,]+|[-–—])',
      ).firstMatch(text);

      if (domesticMatch != null &&
          internationalMatch != null &&
          worldwideMatch != null) {
        return {
          'domestic': _moneyTokenToValue(domesticMatch.group(1)),
          'international': _moneyTokenToValue(internationalMatch.group(1)),
          'worldwide': _moneyTokenToValue(worldwideMatch.group(1)),
        };
      }
    }

    return null;
  }

  static String _absoluteUrl(String href) {
    if (href.startsWith('http://') || href.startsWith('https://')) {
      return href;
    }
    return 'https://www.boxofficemojo.com$href';
  }

  static Future<String?> _fetchImdbIdFromReleaseUrl(String releaseUrl) async {
    try {
      final response = await http.get(Uri.parse(releaseUrl), headers: _headers);
      if (response.statusCode != 200) {
        return null;
      }

      final document = html_parser.parse(response.body);

      // Prefer explicit IMDb title links from anchors.
      for (final anchor in document.querySelectorAll('a[href]')) {
        final href = anchor.attributes['href'] ?? '';
        final match = RegExp(r'/title/(tt\d+)/').firstMatch(href);
        if (match != null) {
          return match.group(1);
        }
      }

      // Fallback: regex over body for title URLs.
      final bodyMatch = RegExp(r'/title/(tt\d+)/').firstMatch(response.body);
      return bodyMatch?.group(1);
    } catch (_) {
      return null;
    }
  }

  /// Scrapes first [limit] yearly releases from Box Office Mojo and returns
  /// BoxOfficeEntry rows keyed by IMDb numeric ID.
  static Future<List<BoxOfficeEntry>> fetchTopBoxOfficeEntriesForYear(
    int year, {
    int limit = 200,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('https://www.boxofficemojo.com/year/world/$year/'),
        headers: _headers,
      );
      if (response.statusCode != 200) {
        return <BoxOfficeEntry>[];
      }

      final document = html_parser.parse(response.body);
      final entries = <BoxOfficeEntry>[];
      final seenIds = <int>{};

      for (final table in document.querySelectorAll('table')) {
        final headers = table
            .querySelectorAll('th')
            .map((th) => th.text.trim().toLowerCase())
            .toList();

        final releaseIndex = headers.indexWhere(
          (h) => h == 'release group' || h == 'release',
        );
        final worldwideIndex = headers.indexWhere((h) => h == 'worldwide');
        final domesticIndex = headers.indexWhere((h) => h == 'domestic');
        final internationalIndex = headers.indexWhere(
          (h) => h == 'international' || h == 'foreign',
        );

        if (releaseIndex < 0 || worldwideIndex < 0 || domesticIndex < 0) {
          continue;
        }

        for (final row in table.querySelectorAll('tr').skip(1)) {
          if (entries.length >= limit) {
            break;
          }

          final cells = row.querySelectorAll('td');
          final maxIndex = [
            releaseIndex,
            worldwideIndex,
            domesticIndex,
            if (internationalIndex >= 0) internationalIndex,
          ].reduce((a, b) => a > b ? a : b);
          if (cells.length <= maxIndex) {
            continue;
          }

          final releaseCell = cells[releaseIndex];
          final anchor = releaseCell.querySelector('a[href]');
          if (anchor == null) {
            continue;
          }

          final href = anchor.attributes['href'];
          if (href == null || href.isEmpty) {
            continue;
          }

          final releaseUrl = _absoluteUrl(href);
          final imdbId = await _fetchImdbIdFromReleaseUrl(releaseUrl);
          if (imdbId == null) {
            continue;
          }

          final imdbDigits = imdbId.replaceAll(RegExp(r'[^0-9]'), '');
          final numericId = imdbDigits.isEmpty
              ? null
              : int.tryParse(imdbDigits);
          if (numericId == null || seenIds.contains(numericId)) {
            continue;
          }

          final title = anchor.text.trim();
          final worldwide = _parseMoney(cells[worldwideIndex].text);
          final domestic = _parseMoney(cells[domesticIndex].text);
          final international = internationalIndex >= 0
              ? _parseMoney(cells[internationalIndex].text)
              : (worldwide - domestic).clamp(0, worldwide);

          seenIds.add(numericId);
          entries.add(
            BoxOfficeEntry(
              id: numericId,
              title: title,
              domestic: domestic,
              international: international,
              worldwide: worldwide,
              url: releaseUrl,
            ),
          );
        }

        if (entries.length >= limit) {
          break;
        }
      }

      return entries;
    } catch (_) {
      return <BoxOfficeEntry>[];
    }
  }

  /// Scrapes Box Office Mojo for revenue data given an IMDb ID (e.g., tt0111161)
  /// Returns a map with keys: 'domestic', 'international', 'worldwide'
  static Future<Map<String, String>?> fetchRevenue(String imdbId) async {
    final url = 'https://www.boxofficemojo.com/title/$imdbId/';
    final response = await http.get(Uri.parse(url), headers: _headers);
    if (response.statusCode != 200) {
      print('BoxOfficeMojoScraper: HTTP error ${response.statusCode}');
      return null;
    }

    final document = html_parser.parse(response.body);

    // Prefer explicit summary rows first because they handle
    // International (–) robustly and avoid table ambiguity.
    final labeled = _extractLabeledGrosses(document);
    if (labeled != null) {
      final normalized = _normalizeGrosses(
        domestic: labeled['domestic'] ?? r'$0',
        international: labeled['international'] ?? r'$0',
        worldwide: labeled['worldwide'] ?? r'$0',
      );
      return {
        'domestic': normalized.domestic,
        'international': normalized.international,
        'worldwide': normalized.worldwide,
      };
    }

    // Fallback strategy: use release table with
    // [Domestic, International, Worldwide] columns.
    for (final table in document.querySelectorAll('table')) {
      final headers = table
          .querySelectorAll('th')
          .map((th) => th.text.trim().toLowerCase())
          .toList();
      final domesticIndex = headers.indexWhere((h) => h == 'domestic');
      final internationalIndex = headers.indexWhere(
        (h) => h == 'international',
      );
      final worldwideIndex = headers.indexWhere((h) => h == 'worldwide');

      if (domesticIndex < 0 || internationalIndex < 0 || worldwideIndex < 0) {
        continue;
      }

      for (final row in table.querySelectorAll('tr').skip(1)) {
        final cells = row.querySelectorAll('td');
        final maxIndex = [
          domesticIndex,
          internationalIndex,
          worldwideIndex,
        ].reduce((a, b) => a > b ? a : b);
        if (cells.length <= maxIndex) {
          continue;
        }

        final domestic = _moneyTokenToValue(cells[domesticIndex].text.trim());
        final international = _moneyTokenToValue(
          cells[internationalIndex].text.trim(),
        );
        final worldwide = _moneyTokenToValue(cells[worldwideIndex].text.trim());
        if (worldwide.contains(r'$')) {
          final normalized = _normalizeGrosses(
            domestic: domestic,
            international: international,
            worldwide: worldwide,
          );
          return {
            'domestic': normalized.domestic,
            'international': normalized.international,
            'worldwide': normalized.worldwide,
          };
        }
      }
    }

    return null;
  }
}
