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

  test(
    'parses winner flag case-insensitively and keeps multiline fields',
    () async {
      const csv =
          'Ceremony,Year,Class,CanonicalCategory,Category,Film,FilmId,Name,Nominees,NomineeIds,Winner,Detail,Note,Citation\r\n'
          '98,2025,Music,MUSIC (Original Song),Music (Original Song),KPop Demon Hunters,tt1234567,Music Team,Ejae,nm1111111,true,Golden,"Line 1\nLine 2",Source A\r\n';

      final winners =
          await OscarWinnerFromNomineeCsvService.loadOscarWinnersFromCsvString(
            csv,
            saveNominees: false,
          );

      expect(winners.length, 1);
      expect(winners.first.winner, true);
      expect(winners.first.note, 'Line 1\nLine 2');
      expect(winners.first.citation, 'Source A');
    },
  );

  test('handles slash year format by deriving ceremony year', () async {
    const csv =
        'Ceremony,Year,Class,CanonicalCategory,Category,Film,FilmId,Name,Nominees,NomineeIds,Winner,Detail,Note,Citation\r\n'
        '1,1927/28,Acting,ACTOR IN A LEADING ROLE,ACTOR,The Last Command,tt0019071,Emil Jannings,Emil Jannings,nm0417837,TRUE,,,\r\n';

    final winners =
        await OscarWinnerFromNomineeCsvService.loadOscarWinnersFromCsvString(
          csv,
          saveNominees: false,
        );

    expect(winners.length, 1);
    expect(winners.first.yearFilm, 1927);
    expect(winners.first.yearCeremony, 1928);
  });

  test('skips rows when canonical category column is missing', () async {
    const csv =
        'Ceremony,Year,Class,Category,Film,FilmId,Name,Nominees,NomineeIds,Winner,Detail,Note,Citation\r\n'
        '98,2025,Music,Music (Original Song),KPop Demon Hunters,tt1234567,Music Team,Ejae,nm1111111,TRUE,,,\r\n';

    final winners =
        await OscarWinnerFromNomineeCsvService.loadOscarWinnersFromCsvString(
          csv,
          saveNominees: false,
          verbose: false,
        );

    expect(winners, isEmpty);
  });
}
