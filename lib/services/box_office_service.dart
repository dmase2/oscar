import 'dart:collection';
import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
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

  /// How many films are fetched at once: quicker than one by one, without
  /// flooding the site.
  static const int _workers = 4;

  /// Refreshes the top films of the last [yearsBack] years from Box Office
  /// Mojo.
  ///
  /// Each film is saved as it arrives, so one that fails, or cancelling, keeps
  /// the rest. Failures are kept for the audit log. [box], [client] and [now]
  /// are for tests.
  Future<BoxOfficeMojoUpdateResult> updateBoxOfficeDataFromMojo({
    int yearsBack = 1,
    int maxRetries = 2,
    Duration initialBackoff = const Duration(milliseconds: 350),
    bool Function()? shouldCancel,
    void Function(BoxOfficeMojoUpdateProgress progress)? onProgress,
    Box<BoxOfficeEntry>? box,
    http.Client? client,
    DateTime? now,
  }) async {
    final entryBox = box ?? DatabaseService.instance.boxOfficeEntryBox;
    final httpClient = client ?? http.Client();
    final scraper = BoxOfficeMojoScraper(httpClient);
    final currentYear = (now ?? DateTime.now()).year;
    final years = [
      for (var i = yearsBack < 1 ? 0 : yearsBack - 1; i >= 0; i--)
        currentYear - i,
    ];
    bool cancelled() => shouldCancel?.call() ?? false;

    var processed = 0;
    var updated = 0;
    var retries = 0;
    final failures = <Map<String, dynamic>>[];

    Future<T> withRetry<T>(Future<T> Function() fetch) async {
      for (var attempt = 0; ; attempt++) {
        try {
          return await fetch();
        } catch (_) {
          if (attempt >= maxRetries || cancelled()) rethrow;
          retries++;
          await Future<void>.delayed(initialBackoff * (1 << attempt));
        }
      }
    }

    BoxOfficeMojoUpdateResult result({String? abortReason}) =>
        BoxOfficeMojoUpdateResult(
          processed: processed,
          updated: updated,
          failed: failures.length,
          retries: retries,
          cancelled: cancelled(),
          abortReason: abortReason,
          auditedFailures: failures.length,
        );

    try {
      final films = <({int year, MojoListing listing})>[];
      for (final year in years) {
        if (cancelled()) return result();
        try {
          final listings = await withRetry(() => scraper.fetchYear(year));
          films.addAll([for (final l in listings) (year: year, listing: l)]);
        } catch (e) {
          return result(
            abortReason:
                'Could not load the $year list from Box Office Mojo. Check '
                'your connection and try again. ($e)',
          );
        }
      }
      if (films.isEmpty) {
        return result(
          abortReason:
              'Box Office Mojo lists no films for ${years.join(', ')} yet. '
              'Try a larger range.',
        );
      }

      void report(String title) => onProgress?.call(
        BoxOfficeMojoUpdateProgress(
          processed: processed,
          total: films.length,
          updated: updated,
          failed: failures.length,
          currentTitle: title,
        ),
      );
      report('');

      final queue = Queue.of(films);
      Future<void> work() async {
        while (queue.isNotEmpty && !cancelled()) {
          final (:year, :listing) = queue.removeFirst();
          try {
            final film = await withRetry(() => scraper.fetchFilm(listing.url));
            // A double bill's earnings belong to no one film.
            if (film != null && _saveFilm(entryBox, film, listing.url)) {
              updated++;
            }
          } catch (e) {
            failures.add({
              'title': listing.title,
              'year': year,
              'url': listing.url,
              'reason': '$e',
            });
          }
          processed++;
          report(listing.title);
        }
      }

      await Future.wait([for (var i = 0; i < _workers; i++) work()]);
    } finally {
      if (client == null) httpClient.close();
    }

    if (failures.isNotEmpty) {
      await _saveMojoFailureAudit(
        selectedYears: years,
        processed: processed,
        updated: updated,
        failed: failures.length,
        retries: retries,
        cancelled: cancelled(),
        failures: failures,
      );
    }
    if (!cancelled() && failures.length < processed) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _dbMojoUpdatedAtKey,
        DateTime.now().toIso8601String(),
      );
    }
    return result();
  }

  /// Saves [film], keeping the title and link of one already known. Returns
  /// whether its figures changed.
  bool _saveFilm(Box<BoxOfficeEntry> box, MojoFilm film, String url) {
    final existing = box.get(film.imdbId);
    if (existing != null &&
        existing.domestic == film.domestic &&
        existing.international == film.international &&
        existing.worldwide == film.worldwide) {
      return false;
    }
    box.put(
      BoxOfficeEntry(
        id: film.imdbId,
        title: existing?.title ?? film.title,
        domestic: film.domestic,
        international: film.international,
        worldwide: film.worldwide,
        url: existing?.url ?? url,
      ),
    );
    return true;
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
