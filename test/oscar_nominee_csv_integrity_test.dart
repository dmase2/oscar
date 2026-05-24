import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('oscar_nominee.csv has no shifted winner/detail fields', () async {
    final csvData = await File('assets/data/oscar_nominee.csv').readAsString();
    final rows = const CsvDecoder().convert(csvData);

    expect(rows, isNotEmpty);

    final header = rows.first
        .map((h) => h.toString().trim().toLowerCase())
        .toList();
    final winnerIdx = header.indexOf('winner');
    final nomineesIdx = header.indexOf('nominees');
    final nomineeIdsIdx = header.indexOf('nomineeids');

    expect(winnerIdx, isNonNegative, reason: 'Missing Winner column');
    expect(nomineesIdx, isNonNegative, reason: 'Missing Nominees column');
    expect(nomineeIdsIdx, isNonNegative, reason: 'Missing NomineeIds column');

    final allowedWinnerValues = {'', 'TRUE', 'FALSE'};
    final badWinnerRows = <String>[];
    final mergedNomineeIdRows = <String>[];

    for (var i = 1; i < rows.length; i++) {
      final row = rows[i];
      final line = i + 1;

      if (row.length < header.length) {
        badWinnerRows.add(
          'line $line: short row (${row.length}/${header.length})',
        );
        continue;
      }

      final winner = row[winnerIdx].toString().trim().toUpperCase();
      if (!allowedWinnerValues.contains(winner)) {
        badWinnerRows.add('line $line: winner="${row[winnerIdx]}"');
      }

      final nominees = row[nomineesIdx].toString();
      final nomineeIds = row[nomineeIdsIdx].toString().trim();
      if (nomineeIds.isEmpty && RegExp(r'nm\d{6,}').hasMatch(nominees)) {
        mergedNomineeIdRows.add(
          'line $line: nominees contains id but nomineeIds empty (nominees="$nominees")',
        );
      }
    }

    expect(
      badWinnerRows,
      isEmpty,
      reason:
          'Found rows with invalid Winner values, possible column shift:\n${badWinnerRows.join('\n')}',
    );

    expect(
      mergedNomineeIdRows,
      isEmpty,
      reason:
          'Found rows where NomineeIds appears merged into Nominees:\n${mergedNomineeIdRows.join('\n')}',
    );
  });
}
