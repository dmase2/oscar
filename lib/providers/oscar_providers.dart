import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/oscar_winner.dart';
import '../services/build_oscar_winner.dart';
import '../services/database_service.dart';

final learnModeProvider = NotifierProvider<_LearnModeNotifier, bool>(
  _LearnModeNotifier.new,
);

class _LearnModeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
  void set(bool value) => state = value;
}

final databaseServiceProvider = Provider<DatabaseService>((ref) {
  return DatabaseService.instance;
});

/// Set to true after a manual "Clear Database" to suppress the auto-reload
/// that oscarDataProvider would otherwise trigger when it sees an empty DB.
final dbExplicitlyClearedProvider = NotifierProvider<_DbClearedNotifier, bool>(
  _DbClearedNotifier.new,
);

class _DbClearedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

// State provider to track database refresh state - increment to force reload
final databaseRefreshProvider = NotifierProvider<_DatabaseRefreshNotifier, int>(
  _DatabaseRefreshNotifier.new,
);

class _DatabaseRefreshNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void refresh() => state++;
}

final oscarDataProvider = FutureProvider<List<OscarWinner>>((ref) async {
  final dbService = ref.read(databaseServiceProvider);
  // Watch the refresh provider to trigger reloads when database changes
  ref.watch(databaseRefreshProvider);

  var data = List<OscarWinner>.from(dbService.getAllOscarWinners());
  if (kDebugMode)
    print('DEBUG: oscarDataProvider loaded ${data.length} records');

  // Auto-load data if database is empty (first-time setup).
  // Skip if the user explicitly cleared the DB — they want it to stay empty.
  final explicitlyCleared = ref.watch(dbExplicitlyClearedProvider);
  if (data.isEmpty && !explicitlyCleared) {
    if (kDebugMode)
      print('DEBUG: Database is empty - auto-loading data from CSV...');
    try {
      // Import the service class
      final winners =
          await OscarWinnerFromNomineeCsvService.loadOscarWinnersFromNomineeCsv();
      await dbService.insertOscarWinners(winners);
      data = List<OscarWinner>.from(dbService.getAllOscarWinners());
      if (kDebugMode)
        print('DEBUG: Auto-loaded ${data.length} records from CSV');
    } catch (e) {
      if (kDebugMode) print('DEBUG: Failed to auto-load data from CSV: $e');
      if (kDebugMode)
        print('DEBUG: User will need to manually load via Settings');
    }
  }

  return data;
});

// Enhanced helper provider to manually refresh oscar data with better logic
final refreshOscarDataProvider = Provider<void Function()>((ref) {
  return () {
    final dbService = ref.read(databaseServiceProvider);

    // Increment refresh counter to invalidate oscarDataProvider
    ref.read(databaseRefreshProvider.notifier).refresh();

    // Provide helpful debug info
    if (kDebugMode) {
      final count = dbService.getAllOscarWinners().length;
      if (count == 0) {
        print(
          'DEBUG: Refresh triggered but database is empty ($count records)',
        );
        print('DEBUG: Use Settings > "Reload Database from CSV" to load data');
      } else {
        print(
          'DEBUG: Oscar data providers refreshed ($count records available)',
        );
      }
    }
  };
});

final oscarsByDecadeProvider = FutureProvider.family<List<OscarWinner>, int>((
  ref,
  decade,
) async {
  final allOscars = await ref.watch(oscarDataProvider.future);

  // If decade is -1 (kAllDecades), return all oscars
  if (decade == -1) {
    return allOscars;
  }

  final endYear = decade + 9;
  return allOscars
      .where((o) => o.yearFilm >= decade && o.yearFilm <= endYear)
      .toList();
});

final availableDecadesProvider = FutureProvider<List<int>>((ref) async {
  final allOscars = await ref.watch(oscarDataProvider.future);
  final decades = <int>{};
  for (final oscar in allOscars) {
    final decade = (oscar.yearFilm ~/ 10) * 10;
    decades.add(decade);
  }
  final sortedDecades = decades.toList()..sort();
  if (kDebugMode) {
    print('DEBUG: Available decades (from memory): $sortedDecades');
    final has2000s = sortedDecades.contains(2000);
    final has2010s = sortedDecades.contains(2010);
    print('DEBUG: 2000s available: $has2000s, 2010s available: $has2010s');
  }
  return sortedDecades;
});

final selectedDecadeProvider = NotifierProvider<_SelectedDecadeNotifier, int?>(
  _SelectedDecadeNotifier.new,
);

class _SelectedDecadeNotifier extends Notifier<int?> {
  @override
  int? build() => null;

  void set(int? value) => state = value;
}
