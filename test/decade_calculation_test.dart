import 'package:flutter_test/flutter_test.dart';

int calculateDecade(int yearFilm) => (yearFilm ~/ 10) * 10;

void main() {
  test('calculates decades consistently', () {
    expect(calculateDecade(1999), 1990);
    expect(calculateDecade(2000), 2000);
    expect(calculateDecade(2001), 2000);
    expect(calculateDecade(2010), 2010);
    expect(calculateDecade(2019), 2010);
    expect(calculateDecade(2024), 2020);
  });
}
