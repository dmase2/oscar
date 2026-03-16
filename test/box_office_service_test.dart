import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/services/box_office_service.dart';

void main() {
  test('parses box office CSV row with currency values', () {
    final row = [
      '1977',
      'Saturday Night Fever',
      r'$94,213,184',
      r'$1,152',
      r'$94,214,336',
      'tt0076666',
      'https://www.boxofficemojo.com/release/rl2926544385/?ref_=bo_yld_table_8',
    ];

    final entry = BoxOfficeService.instance.parseCsvRowForTest(row);

    expect(entry.title, 'Saturday Night Fever');
    expect(entry.domestic, 94213184);
    expect(entry.international, 1152);
    expect(entry.worldwide, 94214336);
    expect(entry.id, 76666);
    expect(
      entry.url,
      'https://www.boxofficemojo.com/release/rl2926544385/?ref_=bo_yld_table_8',
    );
  });

  test(
    'parses legacy row with explicit international and worldwide columns',
    () {
      final row = [
        'Avatar',
        r'$785,221,649',
        r'$2,138,484,377',
        r'$2,923,706,026',
        'tt0499549',
        'https://www.boxofficemojo.com/title/tt0499549/',
      ];

      final entry = BoxOfficeService.instance.parseCsvRowForTest(row);

      expect(entry.title, 'Avatar');
      expect(entry.domestic, 785221649);
      expect(entry.international, 2138484377);
      expect(entry.worldwide, 2923706026);
      expect(entry.id, 499549);
    },
  );

  test(
    'parses legacy row without international and derives it from totals',
    () {
      final row = [
        'The Matrix',
        r'$171,479,930',
        r'$467,222,728',
        'tt0133093',
        'https://www.boxofficemojo.com/title/tt0133093/',
      ];

      final entry = BoxOfficeService.instance.parseCsvRowForTest(row);

      expect(entry.title, 'The Matrix');
      expect(entry.domestic, 171479930);
      expect(entry.worldwide, 467222728);
      expect(entry.international, 295742798);
      expect(entry.id, 133093);
    },
  );

  test('clamps derived international to zero when worldwide is lower', () {
    final row = [
      'Bad Data Film',
      r'$200',
      r'$100',
      'tt0000123',
      'https://example.com',
    ];

    final entry = BoxOfficeService.instance.parseCsvRowForTest(row);

    expect(entry.domestic, 200);
    expect(entry.worldwide, 100);
    expect(entry.international, 0);
  });

  test('handles non-numeric currency values as zero', () {
    final row = [
      '2025',
      'Unknown Box Office Film',
      'N/A',
      'unknown',
      '-',
      'tt1234567',
      'https://example.com',
    ];

    final entry = BoxOfficeService.instance.parseCsvRowForTest(row);

    expect(entry.domestic, 0);
    expect(entry.international, 0);
    expect(entry.worldwide, 0);
    expect(entry.id, 1234567);
  });
}
