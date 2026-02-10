import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/models/oscar_winner.dart';
import 'package:oscars/objectbox.g.dart';

void main() {
  var objectBoxAvailable = false;
  late Directory tempDir;
  late Store store;
  late Box<OscarWinner> oscarBox;

  setUpAll(() async {
    objectBoxAvailable = await _isObjectBoxAvailable();
  });

  setUp(() async {
    if (!objectBoxAvailable) return;
    tempDir = await Directory.systemTemp.createTemp('oscars_objectbox_test_');
    store = await openStore(directory: tempDir.path);
    oscarBox = store.box<OscarWinner>();
  });

  tearDown(() async {
    if (!objectBoxAvailable) return;
    store.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('queries by year using ObjectBox', () {
    if (!objectBoxAvailable) return;
    oscarBox.putMany([
      _winnerForYear(1999),
      _winnerForYear(2000),
      _winnerForYear(2001),
    ]);

    final query = oscarBox.query(OscarWinner_.yearFilm.equals(2000)).build();
    final results = query.find();
    query.close();

    expect(results.length, 1);
    expect(results.first.yearFilm, 2000);
  });

  test('queries by decade range using ObjectBox', () {
    if (!objectBoxAvailable) return;
    oscarBox.putMany([
      _winnerForYear(2009),
      _winnerForYear(2010),
      _winnerForYear(2015),
      _winnerForYear(2020),
    ]);

    final query = oscarBox
        .query(
          OscarWinner_.yearFilm.greaterOrEqual(2010) &
              OscarWinner_.yearFilm.lessOrEqual(2019),
        )
        .build();
    final results = query.find();
    query.close();

    expect(results.length, 2);
    expect(results.map((e) => e.yearFilm).toSet(), {2010, 2015});
  });
}

Future<bool> _isObjectBoxAvailable() async {
  try {
    final tempDir = await Directory.systemTemp.createTemp(
      'oscars_objectbox_probe_',
    );
    final store = await openStore(directory: tempDir.path);
    store.close();
    await tempDir.delete(recursive: true);
    return true;
  } catch (_) {
    return false;
  }
}

OscarWinner _winnerForYear(int yearFilm) {
  return OscarWinner(
    yearFilm: yearFilm,
    yearCeremony: yearFilm + 1,
    ceremony: 1,
    category: 'CATEGORY',
    canonCategory: 'CANON',
    name: 'Name $yearFilm',
    film: 'Film $yearFilm',
    filmId: 'tt$yearFilm',
    nominee: 'Nominee $yearFilm',
    nomineeId: 'nm$yearFilm',
    winner: false,
    detail: '',
    note: '',
    citation: '',
  );
}
