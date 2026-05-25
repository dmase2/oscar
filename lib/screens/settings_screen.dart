import 'dart:convert';
import 'dart:io' show Platform, exit;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:markdown_widget/markdown_widget.dart';
import 'package:oscars/services/build_oscar_winner.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../design_system/design_system.dart';
import '../models/oscar_winner.dart';
import '../providers/oscar_providers.dart';
import '../providers/shade_opacity_provider.dart';
import '../services/box_office_service.dart';
import '../widgets/oscars_app_drawer_widget.dart';

/// Holds the two data-freshness dates shown in Settings.
class _DataInfo {
  final String? csvDataUpdatedAt; // from assets/data/data_info.json
  final String? lastCeremony; // from assets/data/data_info.json
  final String? dbLoadedAt; // from SharedPreferences
  final String? dbMojoUpdatedAt; // from SharedPreferences

  const _DataInfo({
    this.csvDataUpdatedAt,
    this.lastCeremony,
    this.dbLoadedAt,
    this.dbMojoUpdatedAt,
  });
}

class _MojoSyncDialogProgress {
  final int processed;
  final int total;
  final int updated;
  final int failed;
  final String currentTitle;
  final bool isCancelling;

  const _MojoSyncDialogProgress({
    required this.processed,
    required this.total,
    required this.updated,
    required this.failed,
    required this.currentTitle,
    required this.isCancelling,
  });
}

Future<_DataInfo> _loadDataInfo() async {
  String? csvDate;
  String? ceremony;
  try {
    final raw = await rootBundle.loadString('assets/data/data_info.json');
    final json = jsonDecode(raw) as Map<String, dynamic>;
    csvDate = json['dataUpdatedAt'] as String?;
    final c = json['lastCeremony'];
    if (c != null) ceremony = c.toString();
  } catch (_) {}

  final dbLoaded = await BoxOfficeService.getDbLoadedAt();
  final dbMojoUpdated = await BoxOfficeService.getDbMojoUpdatedAt();
  return _DataInfo(
    csvDataUpdatedAt: csvDate,
    lastCeremony: ceremony,
    dbLoadedAt: dbLoaded,
    dbMojoUpdatedAt: dbMojoUpdated,
  );
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late Future<_DataInfo> _dataInfoFuture;
  late final Future<PackageInfo> _packageInfoFuture;

  @override
  void initState() {
    super.initState();
    _dataInfoFuture = _loadDataInfo();
    _packageInfoFuture = PackageInfo.fromPlatform();
  }

  Future<void> _clearDatabase(BuildContext context, WidgetRef ref) async {
    // Confirm action with user
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Database'),
        content: const Text(
          'This will permanently clear the ObjectBox database and Box Office data. Are you sure you want to continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    final dbService = ref.read(databaseServiceProvider);
    final oscarWinnerCount = dbService.oscarBox.count();
    final nomineeCount = dbService.nomineeBox.count();
    final posterCacheCount = dbService.posterCacheBox.count();

    // Show modal progress while clearing
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => WillPopScope(
        onWillPop: () async => false,
        child: const AlertDialog(
          content: SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ),
    );

    // Perform clear operations — including nominees and poster cache so a
    // subsequent reload doesn't accumulate duplicates.
    await Future.microtask(() {
      dbService.oscarBox.removeAll();
      dbService.nomineeBox.removeAll();
      dbService.posterCacheBox.removeAll();
    });
    final boxOfficeCount = await BoxOfficeService.instance.clearBoxOfficeData();
    final totalDeleted =
        oscarWinnerCount + nomineeCount + posterCacheCount + boxOfficeCount;

    // Mark DB as intentionally empty so oscarDataProvider does NOT auto-reload.
    ref.read(dbExplicitlyClearedProvider.notifier).set(true);

    // Dismiss progress
    if (context.mounted) Navigator.of(context).pop();

    // Trigger provider refresh so the UI reflects the empty state.
    ref.read(refreshOscarDataProvider)();

    if (!context.mounted) return;
    setState(() {
      _dataInfoFuture = _loadDataInfo();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Deleted $totalDeleted records '
          '($oscarWinnerCount winners, $nomineeCount nominees, '
          '$posterCacheCount posters, $boxOfficeCount box office).',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onInverseSurface,
          ),
        ),
        backgroundColor: Theme.of(context).colorScheme.inverseSurface,
      ),
    );
  }

  Future<void> _reloadDatabase(BuildContext context, WidgetRef ref) async {
    // Confirm action with user
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reload Database'),
        content: const Text(
          'This will clear the ObjectBox database and Box Office data, then reload winners from CSV. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reload'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    final dbService = ref.read(databaseServiceProvider);

    // Show modal progress while reloading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => WillPopScope(
        onWillPop: () async => false,
        child: const AlertDialog(
          content: SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ),
    );

    // Perform reload operations
    await Future.microtask(() {
      dbService.oscarBox.removeAll();
      dbService.nomineeBox.removeAll();
      dbService.posterCacheBox.removeAll();
    });
    await BoxOfficeService.instance.clearBoxOfficeData();

    // Allow auto-reload logic to run again after an explicit clear.
    ref.read(dbExplicitlyClearedProvider.notifier).set(false);

    final List<OscarWinner> winners =
        await OscarWinnerFromNomineeCsvService.loadOscarWinnersFromNomineeCsv();
    await dbService.insertOscarWinners(winners);

    // Reload BoxOffice CSV into ObjectBox
    await BoxOfficeService.instance.reloadBoxOfficeData();

    // Dismiss progress
    if (context.mounted) Navigator.of(context).pop();

    // Trigger provider refresh using the helper
    ref.read(refreshOscarDataProvider)();

    if (!context.mounted) return;
    setState(() {
      _dataInfoFuture = _loadDataInfo();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Reloaded ${winners.length} records from CSV and re-imported BoxOffice data.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onInverseSurface,
          ),
        ),
        backgroundColor: Theme.of(context).colorScheme.inverseSurface,
      ),
    );
  }

  String _formatIsoLabel(String? raw) {
    if (raw == null || raw.isEmpty) {
      return '—';
    }
    try {
      final dt = DateTime.parse(raw).toLocal();
      return '${dt.year}-'
          '${dt.month.toString().padLeft(2, '0')}-'
          '${dt.day.toString().padLeft(2, '0')} '
          '${dt.hour.toString().padLeft(2, '0')}:'
          '${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return raw;
    }
  }

  Future<void> _updateBoxOfficeMojoData(BuildContext context) async {
    final yearsController = TextEditingController(text: '1');
    final int? yearsBack = await showDialog<int>(
      context: context,
      builder: (ctx) {
        String? validationText;
        String selectedPreset = 'current';

        void applyPreset(
          String preset,
          void Function(void Function()) setDialogState,
        ) {
          setDialogState(() {
            selectedPreset = preset;
            validationText = null;
            if (preset == 'current') {
              yearsController.text = '1';
            } else if (preset == 'two') {
              yearsController.text = '2';
            } else if (preset == 'five') {
              yearsController.text = '5';
            }
          });
        }

        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Update Box Office Mojo Data'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enter how many years back to sync, including the current year.',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Current year'),
                      selected: selectedPreset == 'current',
                      onSelected: (_) => applyPreset('current', setDialogState),
                    ),
                    ChoiceChip(
                      label: const Text('Last 2 years'),
                      selected: selectedPreset == 'two',
                      onSelected: (_) => applyPreset('two', setDialogState),
                    ),
                    ChoiceChip(
                      label: const Text('Last 5 years'),
                      selected: selectedPreset == 'five',
                      onSelected: (_) => applyPreset('five', setDialogState),
                    ),
                    ChoiceChip(
                      label: const Text('Custom'),
                      selected: selectedPreset == 'custom',
                      onSelected: (_) => applyPreset('custom', setDialogState),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: yearsController,
                  keyboardType: TextInputType.number,
                  onChanged: (value) {
                    setDialogState(() {
                      validationText = null;
                      if (value == '1') {
                        selectedPreset = 'current';
                      } else if (value == '2') {
                        selectedPreset = 'two';
                      } else if (value == '5') {
                        selectedPreset = 'five';
                      } else {
                        selectedPreset = 'custom';
                      }
                    });
                  },
                  decoration: InputDecoration(
                    labelText: 'Years back',
                    hintText: '1',
                    errorText: validationText,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  final parsed = int.tryParse(yearsController.text.trim());
                  if (parsed == null || parsed < 1) {
                    setDialogState(() {
                      validationText = 'Enter a whole number 1 or greater.';
                    });
                    return;
                  }
                  Navigator.of(ctx).pop(parsed);
                },
                child: const Text('Update'),
              ),
            ],
          ),
        );
      },
    );
    yearsController.dispose();

    if (yearsBack == null) {
      return;
    }

    final progressNotifier = ValueNotifier<_MojoSyncDialogProgress>(
      const _MojoSyncDialogProgress(
        processed: 0,
        total: 0,
        updated: 0,
        failed: 0,
        currentTitle: '',
        isCancelling: false,
      ),
    );
    var cancelRequested = false;
    var progressNotifierDisposed = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          title: const Text('Syncing Box Office Mojo Data'),
          content: ValueListenableBuilder<_MojoSyncDialogProgress>(
            valueListenable: progressNotifier,
            builder: (context, progress, _) {
              final progressValue = progress.total > 0
                  ? progress.processed / progress.total
                  : null;
              return SizedBox(
                width: 340,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(value: progressValue),
                    const SizedBox(height: 12),
                    Text('Processed ${progress.processed} / ${progress.total}'),
                    Text(
                      'Updated: ${progress.updated}   Failed: ${progress.failed}',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      progress.isCancelling
                          ? 'Cancelling after current request...'
                          : progress.currentTitle.isEmpty
                          ? 'Starting...'
                          : 'Current: ${progress.currentTitle}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              );
            },
          ),
          actions: [
            ValueListenableBuilder<_MojoSyncDialogProgress>(
              valueListenable: progressNotifier,
              builder: (context, progress, _) {
                return TextButton(
                  onPressed: progress.isCancelling
                      ? null
                      : () {
                          cancelRequested = true;
                          final current = progressNotifier.value;
                          progressNotifier.value = _MojoSyncDialogProgress(
                            processed: current.processed,
                            total: current.total,
                            updated: current.updated,
                            failed: current.failed,
                            currentTitle: current.currentTitle,
                            isCancelling: true,
                          );
                        },
                  child: Text(
                    progress.isCancelling ? 'Cancelling...' : 'Cancel',
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );

    BoxOfficeMojoUpdateResult? result;
    Object? syncError;
    try {
      result = await BoxOfficeService.instance.updateBoxOfficeDataFromMojo(
        yearsBack: yearsBack,
        shouldCancel: () => cancelRequested,
        onProgress: (progress) {
          if (progressNotifierDisposed) {
            return;
          }
          final current = progressNotifier.value;
          progressNotifier.value = _MojoSyncDialogProgress(
            processed: progress.processed,
            total: progress.total,
            updated: progress.updated,
            failed: progress.failed,
            currentTitle: progress.currentTitle,
            isCancelling: current.isCancelling,
          );
        },
      );
    } catch (e) {
      syncError = e;
    } finally {
      progressNotifierDisposed = true;
      progressNotifier.dispose();
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    }

    if (!context.mounted) {
      return;
    }

    setState(() {
      _dataInfoFuture = _loadDataInfo();
    });

    if (result != null) {
      if (result.abortReason != null && result.abortReason!.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.abortReason!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onInverseSurface,
              ),
            ),
            backgroundColor: Theme.of(context).colorScheme.inverseSurface,
          ),
        );
        return;
      }

      if (result.processed == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No matching records found in the local database for the selected year range. Try a larger range or reload database from CSV.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onInverseSurface,
              ),
            ),
            backgroundColor: Theme.of(context).colorScheme.inverseSurface,
          ),
        );
        return;
      }

      final summary = result.cancelled
          ? 'BoxOffice Mojo sync cancelled: processed ${result.processed}, updated ${result.updated}, failed ${result.failed}, retries ${result.retries}, audited ${result.auditedFailures} failures.'
          : 'BoxOffice Mojo sync complete: processed ${result.processed}, updated ${result.updated}, failed ${result.failed}, retries ${result.retries}, audited ${result.auditedFailures} failures.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            summary,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onInverseSurface,
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.inverseSurface,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'BoxOffice Mojo sync failed: $syncError',
          style: TextStyle(color: Theme.of(context).colorScheme.onError),
        ),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _exitApplication(BuildContext context) async {
    // Show confirmation dialog
    final bool? shouldExit = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Exit Application'),
          content: const Text('Are you sure you want to exit the application?'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Exit'),
            ),
          ],
        );
      },
    );

    if (shouldExit == true) {
      if (!kIsWeb) {
        // For mobile and desktop platforms
        if (Platform.isIOS) {
          // iOS doesn't allow programmatic app termination
          // Show a message explaining this limitation
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'iOS does not allow apps to exit programmatically. Please use the home button or app switcher.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onInverseSurface,
                  ),
                ),
                backgroundColor: Theme.of(context).colorScheme.inverseSurface,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        } else if (Platform.isAndroid) {
          // Android - use SystemNavigator.pop()
          SystemNavigator.pop();
        } else if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
          // Desktop platforms - exit the application
          exit(0);
        } else {
          // Fallback for other platforms
          SystemNavigator.pop();
        }
      } else {
        // Web platform - just close the tab/window (limited by browser)
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Please close the browser tab to exit.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onInverseSurface,
                ),
              ),
              backgroundColor: Theme.of(context).colorScheme.inverseSurface,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    }
  }

  Future<void> _openChangelog(BuildContext context) async {
    try {
      final changelog = await rootBundle.loadString('assets/CHANGELOG.md');
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Changelog'),
          content: SizedBox(
            width: double.maxFinite,
            height: MediaQuery.of(ctx).size.height * 0.6,
            child: MarkdownWidget(data: changelog, shrinkWrap: true),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to load changelog.')),
      );
    }
  }

  Future<void> _showMojoAuditLog(BuildContext context) async {
    try {
      final rawAudit = await BoxOfficeService.getLastMojoFailureAuditJson();
      if (!context.mounted) return;

      if (rawAudit == null || rawAudit.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No BoxOffice Mojo audit log found.')),
        );
        return;
      }

      String formattedAudit = rawAudit;
      try {
        final decoded = jsonDecode(rawAudit);
        const encoder = JsonEncoder.withIndent('  ');
        formattedAudit = encoder.convert(decoded);
      } catch (_) {}

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('BoxOffice Mojo Audit Log'),
          content: SizedBox(
            width: double.maxFinite,
            height: MediaQuery.of(ctx).size.height * 0.6,
            child: SingleChildScrollView(
              child: SelectableText(
                formattedAudit,
                style: Theme.of(
                  ctx,
                ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to load BoxOffice Mojo audit log.'),
        ),
      );
    }
  }

  /// Print box office entries in chunks of 50 to the console
  Future<void> _printBoxOfficeEntries(
    BuildContext context,
    WidgetRef ref,
  ) async {
    // Fetch all entries using BoxOfficeService
    final entries = BoxOfficeService.instance.getAllBoxOfficeEntries();
    if (entries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No BoxOffice entries found')),
      );
      return;
    }
    for (var i = 0; i < entries.length; i += 50) {
      final end = min(i + 50, entries.length);
      final chunk = entries.sublist(i, end);
      print('--- BoxOffice Entries ${i + 1} to $end ---');
      for (var e in chunk) {
        print(
          '${e.id}, ${e.title}, ${e.domestic}, ${e.international}, ${e.worldwide}, ${e.url}',
        );
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Printed ${entries.length} BoxOffice entries to console'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      drawer: const OscarsAppDrawer(selected: 'settings'),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: ListView(
          children: [
            // Persistent slider for shade opacity in learning mode
            Text(
              'Learning Mode Shade Opacity',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            OscarSpacing.space2,
            Consumer(
              builder: (context, ref, _) {
                final opacity = ref.watch(shadeOpacityProvider);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Slider(
                      value: opacity,
                      min: 0.1,
                      max: 1.0,
                      divisions: 18,
                      label: opacity.toStringAsFixed(2),
                      onChanged: (value) {
                        ref
                            .read(shadeOpacityProvider.notifier)
                            .setOpacity(value);
                      },
                    ),
                    Text('Current: ${(opacity * 100).toStringAsFixed(0)}%'),
                  ],
                );
              },
            ),
            const Divider(height: 32),
            // Design System Demo Link (hidden)
            // OscarButton(
            //   text: 'Design System Demo',
            //   onPressed: () {
            //     Navigator.pushNamed(context, '/design_system');
            //   },
            //   variant: OscarButtonVariant.secondary,
            //   isFullWidth: true,
            // ),
            // OscarSpacing.space4,
            OscarButton(
              text: 'Clear ObjectBox Database',
              onPressed: () => _clearDatabase(context, ref),
              variant: OscarButtonVariant.secondary,
              isFullWidth: true,
            ),
            OscarSpacing.space4,
            OscarButton(
              text: 'Reload Database from CSV',
              onPressed: () => _reloadDatabase(context, ref),
              variant: OscarButtonVariant.primary,
              isFullWidth: true,
            ),
            OscarSpacing.space4,
            OscarButton(
              text: 'Update BoxOffice Mojo Data',
              onPressed: () => _updateBoxOfficeMojoData(context),
              variant: OscarButtonVariant.primary,
              isFullWidth: true,
            ),
            OscarSpacing.space4,
            OscarButton(
              text: 'Show BoxOffice Mojo Audit Log',
              onPressed: () => _showMojoAuditLog(context),
              variant: OscarButtonVariant.secondary,
              isFullWidth: true,
            ),
            OscarSpacing.space4,
            OscarButton(
              text: 'Print ObjectBox Database',
              onPressed: () {
                final dbService = ref.read(databaseServiceProvider);
                dbService.getAllOscarWinners();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Printed ObjectBox records to console.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onInverseSurface,
                      ),
                    ),
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.inverseSurface,
                  ),
                );
              },
              variant: OscarButtonVariant.secondary,
              isFullWidth: true,
            ),
            const SizedBox(height: 16),
            OscarButton(
              text: 'Print BoxOffice Entries',
              onPressed: () => _printBoxOfficeEntries(context, ref),
              variant: OscarButtonVariant.secondary,
              isFullWidth: true,
            ),
            OscarSpacing.space4,
            OscarButton(
              text: 'Exit Application',
              onPressed: () => _exitApplication(context),
              variant: OscarButtonVariant.filled,
              isFullWidth: true,
            ),
            const Divider(height: 32),
            Text('About', style: Theme.of(context).textTheme.headlineMedium),
            OscarSpacing.space2,
            FutureBuilder<_DataInfo>(
              future: _dataInfoFuture,
              builder: (context, snap) {
                final info = snap.data;
                String csvLabel = info?.csvDataUpdatedAt ?? '—';
                if (info?.lastCeremony != null) {
                  csvLabel += '  (ceremony ${info!.lastCeremony})';
                }
                String dbLabel = '—';
                if (info?.dbLoadedAt != null) {
                  dbLabel = _formatIsoLabel(info!.dbLoadedAt);
                }
                final mojoLabel = _formatIsoLabel(info?.dbMojoUpdatedAt);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Data Information',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    OscarSpacing.space2,
                    _DataInfoRow(label: 'CSV data as of', value: csvLabel),
                    const SizedBox(height: 4),
                    _DataInfoRow(label: 'Database loaded', value: dbLabel),
                    const SizedBox(height: 4),
                    _DataInfoRow(
                      label: 'BoxOffice Mojo sync',
                      value: mojoLabel,
                    ),
                  ],
                );
              },
            ),
            const Divider(height: 32),
            Text('About', style: Theme.of(context).textTheme.headlineMedium),
            OscarSpacing.space2,
            FutureBuilder<PackageInfo>(
              future: _packageInfoFuture,
              builder: (context, snapshot) {
                final version = snapshot.data?.version ?? '—';
                final buildNumber = snapshot.data?.buildNumber;
                final buildSuffix = buildNumber == null || buildNumber.isEmpty
                    ? ''
                    : ' ($buildNumber)';
                return Text('Version $version$buildSuffix');
              },
            ),
            OscarSpacing.space2,
            OscarButton(
              text: 'View Changelog',
              onPressed: () => _openChangelog(context),
              variant: OscarButtonVariant.secondary,
              isFullWidth: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// Simple two-column label / value row used in the Data Information section.
class _DataInfoRow extends StatelessWidget {
  const _DataInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 140,
          child: Text(
            '$label:',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: Text(value, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }
}
