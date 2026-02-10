import 'package:flutter_test/flutter_test.dart';
import 'package:oscars/services/build_oscar_winner.dart';

void main() {
  test('parses nominee CSV rows into OscarWinner models', () async {
    const csv =
        'Ceremony,Year,Class,CanonicalCategory,Category,Film,FilmId,Name,Nominees,NomineeIds,Winner,Detail,Note,Citation\r\n'
        '1,1927/28,Acting,ACTOR IN A LEADING ROLE,ACTOR,The Noose,tt0019217,Richard Barthelmess,Richard Barthelmess,nm0001932,,Nickie Elkins|The Patent Leather Kid,,\r\n'
        '99,2000,Title,BEST PICTURE,BEST PICTURE,Gladiator,tt0172495,Douglas Wick,Scott Rudin|Douglas Wick,nm0929320|nm0940171,TRUE,,,\r\n';

    final winners =
        await OscarWinnerFromNomineeCsvService.loadOscarWinnersFromCsvString(
          csv,
          saveNominees: false,
        );

    expect(winners.length, 2);

    final first = winners.first;
    expect(first.yearFilm, 1927);
    expect(first.yearCeremony, 1928);
    expect(first.canonCategory, 'ACTOR IN A LEADING ROLE');
    expect(first.winner, false);
    expect(first.nominee, 'Richard Barthelmess');
    expect(first.nomineeId, 'nm0001932');

    final second = winners.last;
    expect(second.yearFilm, 2000);
    expect(second.canonCategory, 'BEST PICTURE');
    expect(second.winner, true);
    expect(second.nominee, 'Scott Rudin|Douglas Wick');
    expect(second.nomineeId, 'nm0929320|nm0940171');
  });
}
