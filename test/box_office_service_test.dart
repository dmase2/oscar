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
}
