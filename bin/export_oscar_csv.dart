import 'dart:io';

import 'package:oscars/models/oscar_winner.dart';
import 'package:oscars/services/database_service.dart';

const _header = [
  'Ceremony',
  'Year',
  'Class',
  'CanonicalCategory',
  'Category',
  'Film',
  'FilmId',
  'Name',
  'Nominees',
  'NomineeIds',
  'Winner',
  'Detail',
  'Note',
  'Citation',
];

Future<void> main(List<String> args) async {
  final parsed = _parseArgs(args);
  final yearValue = parsed['year'] ?? parsed['y'];
  if (yearValue == null || yearValue.trim().isEmpty) {
    _printUsage('Missing required --year argument.');
    exitCode = 64;
    return;
  }

  final year = int.tryParse(yearValue.trim());
  if (year == null) {
    _printUsage('Invalid year: "$yearValue"');
    exitCode = 64;
    return;
  }

  final outputPath = parsed['output'] ?? parsed['o'] ?? 'oscars_$year.csv';

  final db = DatabaseService.instance;
  await db.initialize();

  final winners = db.getOscarWinnersByYear(year);
  if (winners.isEmpty) {
    stdout.writeln('No Oscar records found for year $year.');
  }

  winners.sort(_compareWinners);

  final buffer = StringBuffer()..writeln(_header.join(','));
  for (final winner in winners) {
    buffer.writeln(_toCsvRow(winner));
  }

  await File(outputPath).writeAsString(buffer.toString());
  stdout.writeln('Wrote ${winners.length} rows to $outputPath');
}

int _compareWinners(OscarWinner a, OscarWinner b) {
  final ceremonyCompare = a.ceremony.compareTo(b.ceremony);
  if (ceremonyCompare != 0) return ceremonyCompare;

  final categoryCompare = a.canonCategory.compareTo(b.canonCategory);
  if (categoryCompare != 0) return categoryCompare;

  final nameCompare = a.name.compareTo(b.name);
  if (nameCompare != 0) return nameCompare;

  return a.film.compareTo(b.film);
}

String _toCsvRow(OscarWinner winner) {
  final yearValue = _formatYear(winner.yearFilm, winner.yearCeremony);
  final winnerValue = winner.winner ? 'TRUE' : '';

  final fields = [
    winner.ceremony.toString(),
    yearValue,
    winner.className ?? '',
    winner.canonCategory,
    winner.category,
    winner.film,
    winner.filmId,
    winner.name,
    winner.nominee,
    winner.nomineeId,
    winnerValue,
    winner.detail,
    winner.note,
    winner.citation,
  ];

  return fields.map(_escapeCsvField).join(',');
}

String _formatYear(int yearFilm, int yearCeremony) {
  if (yearFilm <= 1929 && yearCeremony == yearFilm + 1) {
    final suffix = (yearCeremony % 100).toString().padLeft(2, '0');
    return '$yearFilm/$suffix';
  }
  return yearFilm.toString();
}

String _escapeCsvField(String value) {
  final needsQuotes =
      value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  if (!needsQuotes) return value;

  final escaped = value.replaceAll('"', '""');
  return '"$escaped"';
}

Map<String, String> _parseArgs(List<String> args) {
  final parsed = <String, String>{};
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg.startsWith('--')) {
      final key = arg.substring(2);
      final value = _nextValue(args, i);
      if (value != null) {
        parsed[key] = value;
        i++;
      }
    } else if (arg.startsWith('-')) {
      final key = arg.substring(1);
      final value = _nextValue(args, i);
      if (value != null) {
        parsed[key] = value;
        i++;
      }
    }
  }
  return parsed;
}

String? _nextValue(List<String> args, int index) {
  if (index + 1 >= args.length) return null;
  final value = args[index + 1];
  if (value.startsWith('-')) return null;
  return value;
}

void _printUsage(String message) {
  stderr.writeln(message);
  stderr.writeln('Usage:');
  stderr.writeln(
    '  dart run bin/export_oscar_csv.dart --year <YYYY> [--output <path>]',
  );
}
