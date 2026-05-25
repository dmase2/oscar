import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/box_office_entry.dart';
import '../objectbox.g.dart';
import 'boxofficemojo_scraper.dart';
import 'database_service.dart';

class BoxOfficeMojoUpdateResult {
  final int processed;
  final int updated;
  final int failed;
  final int retries;
  final bool cancelled;
  final String? abortReason;
  final int auditedFailures;

  const BoxOfficeMojoUpdateResult({
    required this.processed,
    required this.updated,
    required this.failed,
    required this.retries,
    required this.cancelled,
    this.abortReason,
    this.auditedFailures = 0,
  });
}

class BoxOfficeMojoUpdateProgress {
  final int processed;
  final int total;
  final int updated;
  final int failed;
  final String currentTitle;

  const BoxOfficeMojoUpdateProgress({
    required this.processed,
    required this.total,
    required this.updated,
    required this.failed,
    required this.currentTitle,
  });
}

class _BoxOfficeCsvLookup {
  final Map<int, int> yearByImdbId;
  final Map<int, String> imdbIdByNumericId;
  final Map<int, BoxOfficeEntry> entryByNumericId;
  final Map<int, List<int>> orderedImdbIdsByYear;

  const _BoxOfficeCsvLookup({
    required this.yearByImdbId,
    required this.imdbIdByNumericId,
    required this.entryByNumericId,
    required this.orderedImdbIdsByYear,
  });
}

class BoxOfficeService {
  static BoxOfficeService? _instance;

  static const String _dbLoadedAtKey = 'db_loaded_at';
  static const String _dbMojoUpdatedAtKey = 'db_mojo_updated_at';
  static const String _dbMojoFailureAuditKey = 'db_mojo_failure_audit';
  static BoxOfficeService get instance => _instance ??= BoxOfficeService._();

  BoxOfficeService._();

  /// Initialize box office data by loading from CSV if the database is empty
  Future<void> initializeBoxOfficeData() async {
    final box = DatabaseService.instance.boxOfficeEntryBox;

    if (box.isEmpty()) {
      print('🔄 BoxOfficeService: Database is empty, loading from CSV...');
      await _loadBoxOfficeDataFromCSV();
    } else {
      print(
        '🔄 BoxOfficeService: Database has ${box.count()} entries, skipping CSV load',
      );
    }

    // Always debug print first few entries to verify data
    if (kDebugMode) {
      debugPrintSampleEntries();
    }
  }

  /// Load box office data from the CSV file in assets
  Future<void> _loadBoxOfficeDataFromCSV() async {
    try {
      final csvData = await rootBundle.loadString(
        'assets/data/all_boxoffice.csv',
      );

      final rows = await compute(
        (String csv) => const CsvDecoder().convert(csv),
        csvData,
      );
      final entries = rows.skip(1).map((row) => _parseCSVRow(row)).toList();

      final box = DatabaseService.instance.boxOfficeEntryBox;
      box.putMany(entries);

      // Stamp the 'database last loaded' timestamp in SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_dbLoadedAtKey, DateTime.now().toIso8601String());

      print('✅ Loaded ${entries.length} box office entries from CSV');

      // Debug: print first few entries to verify parsing
      if (entries.isNotEmpty) {
        print('🔍 Debug: First 3 parsed entries:');
        for (int i = 0; i < 3 && i < entries.length; i++) {
          final entry = entries[i];
          print(
            '  $i: ${entry.title} -> D:${entry.domestic}, I:${entry.international}, W:${entry.worldwide}',
          );
        }
      }
    } catch (e) {
      print('❌ Error loading box office data: $e');
      rethrow;
    }
  }

  /// Returns the ISO8601 timestamp of when the database was last loaded from
  /// CSV, or null if it has never been loaded on this device.
  static Future<String?> getDbLoadedAt() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_dbLoadedAtKey);
  }

  /// Returns the ISO8601 timestamp of the last successful Box Office Mojo
  /// synchronization, or null if never synced.
  static Future<String?> getDbMojoUpdatedAt() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_dbMojoUpdatedAtKey);
  }

  /// Returns the JSON payload for the last Box Office Mojo failure audit.
  static Future<String?> getLastMojoFailureAuditJson() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_dbMojoFailureAuditKey);
  }

  Future<void> _saveMojoFailureAudit({
    required List<int> selectedYears,
    required int processed,
    required int updated,
    required int failed,
    required int retries,
    required bool cancelled,
    required List<Map<String, dynamic>> failures,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final succeeded = processed - failed;
    final payload = <String, dynamic>{
      'generatedAt': DateTime.now().toIso8601String(),
      'selectedYears': selectedYears,
      'processed': processed,
      'updated': updated,
      'failed': failed,
      'succeeded': succeeded < 0 ? 0 : succeeded,
      'retries': retries,
      'cancelled': cancelled,
      'failedCount': failures.length,
      'failures': failures,
    };
    await prefs.setString(_dbMojoFailureAuditKey, jsonEncode(payload));
  }

  int _parseMoneyValue(String? raw) {
    if (raw == null) {
      return 0;
    }
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? 0 : int.parse(digits);
  }

  Future<_BoxOfficeCsvLookup> _loadCsvLookupFromCsv() async {
    try {
      final csvData = await rootBundle.loadString(
        'assets/data/all_boxoffice.csv',
      );
      final rows = await compute(
        (String csv) => const CsvDecoder().convert(csv),
        csvData,
      );

      final yearByImdbId = <int, int>{};
      final imdbIdByNumericId = <int, String>{};
      final entryByNumericId = <int, BoxOfficeEntry>{};
      final orderedImdbIdsByYear = <int, List<int>>{};
      for (final row in rows.skip(1)) {
        if (row.length < 6) {
          continue;
        }

        final yearRaw = row[0].toString().trim();
        final imdbRaw = row[5].toString().trim();
        final year = int.tryParse(yearRaw);
        final imdbDigits = imdbRaw.replaceAll(RegExp(r'[^0-9]'), '');
        final imdbId = imdbDigits.isEmpty ? null : int.tryParse(imdbDigits);

        if (year != null && imdbId != null) {
          yearByImdbId[imdbId] = year;
          imdbIdByNumericId[imdbId] = imdbRaw;
          final ids = orderedImdbIdsByYear.putIfAbsent(year, () => <int>[]);
          if (!ids.contains(imdbId)) {
            ids.add(imdbId);
          }
          try {
            entryByNumericId[imdbId] = _parseCSVRow(row);
          } catch (_) {
            // Skip malformed rows while preserving available year/ID mapping.
          }
        }
      }

      return _BoxOfficeCsvLookup(
        yearByImdbId: yearByImdbId,
        imdbIdByNumericId: imdbIdByNumericId,
        entryByNumericId: entryByNumericId,
        orderedImdbIdsByYear: orderedImdbIdsByYear,
      );
    } catch (_) {
      return const _BoxOfficeCsvLookup(
        yearByImdbId: <int, int>{},
        imdbIdByNumericId: <int, String>{},
        entryByNumericId: <int, BoxOfficeEntry>{},
        orderedImdbIdsByYear: <int, List<int>>{},
      );
    }
  }

  String _buildCanonicalImdbId(int numericId, String? mappedImdbId) {
    if (mappedImdbId != null && RegExp(r'^tt\d+$').hasMatch(mappedImdbId)) {
      return mappedImdbId;
    }
    final digits = numericId.toString().padLeft(7, '0');
    return 'tt$digits';
  }

  Future<Map<String, String>?> _fetchRevenueWithRetry(
    String imdbId, {
    required int maxRetries,
    required Duration initialBackoff,
    required bool Function() isCancelled,
    void Function()? onRetry,
  }) async {
    final totalAttempts = maxRetries + 1;
    for (var attempt = 0; attempt < totalAttempts; attempt++) {
      try {
        final revenue = await BoxOfficeMojoScraper.fetchRevenue(imdbId);
        if (revenue != null) {
          return revenue;
        }
      } catch (_) {
        // Retry below.
      }

      if (attempt < totalAttempts - 1) {
        onRetry?.call();
        final multiplier = 1 << attempt;
        final delayMs = initialBackoff.inMilliseconds * multiplier;
        if (isCancelled()) {
          return null;
        }
        await Future.delayed(Duration(milliseconds: delayMs));
      }
    }
    return null;
  }

  /// Refreshes box office values from Box Office Mojo and persists updated
  /// values to ObjectBox.
  Future<BoxOfficeMojoUpdateResult> updateBoxOfficeDataFromMojo({
    int yearsBack = 1,
    int maxRetries = 2,
    Duration initialBackoff = const Duration(milliseconds: 350),
    bool Function()? shouldCancel,
    void Function(BoxOfficeMojoUpdateProgress progress)? onProgress,
  }) async {
    final box = DatabaseService.instance.boxOfficeEntryBox;
    var allEntries = box.getAll();

    final normalizedYearsBack = yearsBack < 1 ? 1 : yearsBack;
    final currentYear = DateTime.now().year;
    final minYear = currentYear - (normalizedYearsBack - 1);

    final csvLookup = await _loadCsvLookupFromCsv();
    final imdbYearMap = csvLookup.yearByImdbId;
    final imdbIdMap = csvLookup.imdbIdByNumericId;
    final orderedImdbIdsByYear = csvLookup.orderedImdbIdsByYear;

    final selectedYears = <int>[
      for (int year = minYear; year <= currentYear; year++) year,
    ];

    // For each selected year, take the first 200 records from Box Office Mojo.
    // If fewer than 200 are available for any selected year, abort.
    final selectedIds = <int>{};
    final webEntriesToUpsert = <BoxOfficeEntry>[];
    for (final year in selectedYears) {
      final webEntries =
          await BoxOfficeMojoScraper.fetchTopBoxOfficeEntriesForYear(
            year,
            limit: 200,
          );
      if (webEntries.length < 200) {
        final csvCount = (orderedImdbIdsByYear[year] ?? const <int>[]).length;
        return BoxOfficeMojoUpdateResult(
          processed: 0,
          updated: 0,
          failed: 0,
          retries: 0,
          cancelled: false,
          abortReason:
              'Year $year has only ${webEntries.length} records available from Box Office Mojo (CSV has $csvCount). 200 are required.',
        );
      }

      for (final entry in webEntries.take(200)) {
        selectedIds.add(entry.id);
        webEntriesToUpsert.add(entry);
        imdbYearMap[entry.id] = year;
        imdbIdMap[entry.id] = _buildCanonicalImdbId(
          entry.id,
          imdbIdMap[entry.id],
        );
      }
    }

    if (webEntriesToUpsert.isNotEmpty) {
      box.putMany(webEntriesToUpsert);
      allEntries = box.getAll();
    }

    // Ensure new titles in the selected year window are inserted into ObjectBox
    // before attempting Mojo updates.
    if (csvLookup.entryByNumericId.isNotEmpty && imdbYearMap.isNotEmpty) {
      final targetCsvEntries = selectedIds
          .map((id) => csvLookup.entryByNumericId[id])
          .whereType<BoxOfficeEntry>()
          .toList();

      if (targetCsvEntries.isNotEmpty) {
        final existingIds = allEntries.map((e) => e.id).toSet();
        final missingEntries = targetCsvEntries
            .where((e) => !existingIds.contains(e.id))
            .toList();
        if (missingEntries.isNotEmpty) {
          box.putMany(missingEntries);
          allEntries = box.getAll();
        }
      }
    }

    var entries = imdbYearMap.isEmpty
        ? allEntries
        : allEntries.where((entry) {
            return selectedIds.contains(entry.id);
          }).toList();

    final total = entries.length;

    if (entries.isEmpty) {
      return const BoxOfficeMojoUpdateResult(
        processed: 0,
        updated: 0,
        failed: 0,
        retries: 0,
        cancelled: false,
      );
    }

    var processed = 0;
    var updated = 0;
    var failed = 0;
    var retries = 0;
    var cancelled = false;
    final changed = <BoxOfficeEntry>[];
    final failureAudit = <Map<String, dynamic>>[];

    onProgress?.call(
      BoxOfficeMojoUpdateProgress(
        processed: 0,
        total: total,
        updated: 0,
        failed: 0,
        currentTitle: '',
      ),
    );

    for (final entry in entries) {
      if (shouldCancel?.call() ?? false) {
        cancelled = true;
        break;
      }

      final currentTitle = entry.title;
      var stopAfterCurrent = false;
      try {
        final imdbId = _buildCanonicalImdbId(entry.id, imdbIdMap[entry.id]);
        final revenue = await _fetchRevenueWithRetry(
          imdbId,
          maxRetries: maxRetries,
          initialBackoff: initialBackoff,
          isCancelled: () => shouldCancel?.call() ?? false,
          onRetry: () {
            retries++;
          },
        );
        if (revenue == null) {
          if (shouldCancel?.call() ?? false) {
            cancelled = true;
            stopAfterCurrent = true;
          } else {
            failed++;
            failureAudit.add({
              'title': entry.title,
              'year': imdbYearMap[entry.id],
              'imdbId': imdbId,
              'reason': 'No data returned from Box Office Mojo',
            });
          }
        } else {
          final newDomestic = _parseMoneyValue(revenue['domestic']);
          final newInternational = _parseMoneyValue(revenue['international']);
          final newWorldwide = _parseMoneyValue(revenue['worldwide']);

          final hasAnyValue =
              newDomestic > 0 || newInternational > 0 || newWorldwide > 0;
          if (!hasAnyValue) {
            failed++;
            failureAudit.add({
              'title': entry.title,
              'year': imdbYearMap[entry.id],
              'imdbId': imdbId,
              'reason': 'Could not parse gross values',
            });
          } else if (entry.domestic != newDomestic ||
              entry.international != newInternational ||
              entry.worldwide != newWorldwide) {
            entry.domestic = newDomestic;
            entry.international = newInternational;
            entry.worldwide = newWorldwide;
            changed.add(entry);
            updated++;
          }
        }
      } catch (e) {
        failed++;
        failureAudit.add({
          'title': entry.title,
          'year': imdbYearMap[entry.id],
          'imdbId': _buildCanonicalImdbId(entry.id, imdbIdMap[entry.id]),
          'reason': e.toString(),
        });
      } finally {
        processed++;
        onProgress?.call(
          BoxOfficeMojoUpdateProgress(
            processed: processed,
            total: total,
            updated: updated,
            failed: failed,
            currentTitle: currentTitle,
          ),
        );
      }

      if (stopAfterCurrent) {
        break;
      }
    }

    if (changed.isNotEmpty) {
      box.putMany(changed);
    }

    if (failureAudit.isNotEmpty) {
      await _saveMojoFailureAudit(
        selectedYears: selectedYears,
        processed: processed,
        updated: updated,
        failed: failed,
        retries: retries,
        cancelled: cancelled,
        failures: failureAudit,
      );
    }

    if (!cancelled) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _dbMojoUpdatedAtKey,
        DateTime.now().toIso8601String(),
      );
    }

    return BoxOfficeMojoUpdateResult(
      processed: processed,
      updated: updated,
      failed: failed,
      retries: retries,
      cancelled: cancelled,
      auditedFailures: failureAudit.length,
    );
  }

  /// Parse a single CSV row into a BoxOfficeEntry
  BoxOfficeEntry _parseCSVRow(List<dynamic> row) {
    // New format: Year, Title, Domestic, International, Worldwide, ImdbID, URL
    if (row.length >= 7) {
      final title = row[1].toString();

      // Strip non-digits from currency strings
      final domesticStr = row[2].toString().replaceAll(RegExp(r'[^0-9]'), '');
      final domestic = domesticStr.isEmpty ? 0 : int.parse(domesticStr);

      final internationalStr = row[3].toString().replaceAll(
        RegExp(r'[^0-9]'),
        '',
      );
      final international = internationalStr.isEmpty
          ? 0
          : int.parse(internationalStr);

      final worldwideStr = row[4].toString().replaceAll(RegExp(r'[^0-9]'), '');
      final worldwide = worldwideStr.isEmpty ? 0 : int.parse(worldwideStr);

      // Extract numeric part of IMDb ID (e.g., 'tt1234567' -> '1234567')
      final imdbIdStr = row[5].toString().replaceAll(RegExp(r'[^0-9]'), '');
      return BoxOfficeEntry(
        id: int.parse(imdbIdStr),
        title: title,
        domestic: domestic,
        international: international,
        worldwide: worldwide,
        url: row[6].toString(),
      );
    }

    // Legacy format handling for backward compatibility
    final title = row[0].toString();

    // Strip non-digits from currency strings
    final domesticStr = row[1].toString().replaceAll(RegExp(r'[^0-9]'), '');
    int domestic = domesticStr.isEmpty ? 0 : int.parse(domesticStr);
    int international = 0;
    int worldwide = 0;

    // Check if we have the old format with separate International and Worldwide columns
    if (row.length >= 6) {
      // Old format: Title, Domestic, International, Worldwide, ImdbID, URL
      final internationalStr = row[2].toString().replaceAll(
        RegExp(r'[^0-9]'),
        '',
      );
      international = internationalStr.isEmpty
          ? 0
          : int.parse(internationalStr);

      final worldwideStr = row[3].toString().replaceAll(RegExp(r'[^0-9]'), '');
      worldwide = worldwideStr.isEmpty ? 0 : int.parse(worldwideStr);

      // Extract numeric part of IMDb ID (e.g., 'tt1234567' -> '1234567')
      final imdbIdStr = row[4].toString().replaceAll(RegExp(r'[^0-9]'), '');
      return BoxOfficeEntry(
        id: int.parse(imdbIdStr),
        title: title,
        domestic: domestic,
        international: international,
        worldwide: worldwide,
        url: row[5].toString(),
      );
    } else {
      // Legacy format: Title, Domestic, Worldwide, ImdbID, URL
      final worldwideStr = row[2].toString().replaceAll(RegExp(r'[^0-9]'), '');
      worldwide = worldwideStr.isEmpty ? 0 : int.parse(worldwideStr);
      // Calculate international as worldwide minus domestic
      international = (worldwide - domestic).clamp(0, worldwide);

      // Extract numeric part of IMDb ID (e.g., 'tt1234567' -> '1234567')
      final imdbIdStr = row[3].toString().replaceAll(RegExp(r'[^0-9]'), '');
      return BoxOfficeEntry(
        id: int.parse(imdbIdStr),
        title: title,
        domestic: domestic,
        international: international,
        worldwide: worldwide,
        url: row[4].toString(),
      );
    }
  }

  @visibleForTesting
  BoxOfficeEntry parseCsvRowForTest(List<dynamic> row) => _parseCSVRow(row);

  /// Get all box office entries
  List<BoxOfficeEntry> getAllBoxOfficeEntries() {
    return DatabaseService.instance.boxOfficeEntryBox.getAll();
  }

  /// Get box office entry by IMDb ID
  BoxOfficeEntry? getBoxOfficeEntryById(int imdbId) {
    final box = DatabaseService.instance.boxOfficeEntryBox;
    return box.get(imdbId);
  }

  /// Get box office entries for a specific title (case-insensitive)
  List<BoxOfficeEntry> getBoxOfficeEntriesByTitle(String title) {
    final box = DatabaseService.instance.boxOfficeEntryBox;
    final query = box
        .query(BoxOfficeEntry_.title.contains(title, caseSensitive: false))
        .build();
    final results = query.find();
    query.close();
    return results;
  }

  /// Force reload box office data from CSV (useful for testing or updates)
  Future<void> reloadBoxOfficeData() async {
    final box = DatabaseService.instance.boxOfficeEntryBox;
    box.removeAll(); // Clear existing data
    await _loadBoxOfficeDataFromCSV();
  }

  /// Clear all box office data
  Future<int> clearBoxOfficeData() async {
    final box = DatabaseService.instance.boxOfficeEntryBox;
    final deletedCount = box.count();
    box.removeAll();
    return deletedCount;
  }

  /// Get count of box office entries
  int getBoxOfficeEntryCount() {
    return DatabaseService.instance.boxOfficeEntryBox.count();
  }

  /// Debug method to print sample entries with their values
  void debugPrintSampleEntries() {
    final entries = getAllBoxOfficeEntries();
    print('🔍 Debug: Total box office entries: ${entries.length}');

    if (entries.isNotEmpty) {
      print('🔍 Debug: First 3 entries:');
      for (int i = 0; i < 3 && i < entries.length; i++) {
        final entry = entries[i];
        print('  Entry $i: ${entry.title}');
        print('    Domestic: ${entry.domestic}');
        print('    International: ${entry.international}');
        print('    Worldwide: ${entry.worldwide}');
      }
    }
  }
}
