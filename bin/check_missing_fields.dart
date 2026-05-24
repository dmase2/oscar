import 'dart:io';

import 'package:csv/csv.dart';

void main() async {
  final file = File('assets/data/oscar_nominee.csv');
  final csvData = await file.readAsString();
  final rows = const CsvDecoder().convert(csvData);

  final header = rows.first
      .map((e) => e.toString().trim().toLowerCase())
      .toList();
  final expected = header.length;

  var missingCount = 0;
  for (var i = 1; i < rows.length; i++) {
    final row = rows[i];

    final map = {
      for (var j = 0; j < header.length && j < row.length; j++)
        header[j]: row[j]?.toString() ?? '',
    };

    if (map['year'] == null ||
        map['canonicalcategory'] == null ||
        map['name'] == null) {
      missingCount++;
      print(
        'MISSING_FIELDS rowIndex=$i line=${i + 1} len=${row.length} expected=$expected',
      );
      print('ROW=$row');
    }
  }

  print('expected_fields=$expected');
  print('rows_total=${rows.length - 1}');
  print('rows_with_missing_fields=$missingCount');
}
