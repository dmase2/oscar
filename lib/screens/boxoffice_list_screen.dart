import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/oscars_app_drawer_widget.dart';

enum _SortableColumn { title, worldwide, domestic }

class BoxOfficeListScreen extends StatefulWidget {
  const BoxOfficeListScreen({super.key});

  @override
  State<BoxOfficeListScreen> createState() => _BoxOfficeListScreenState();
}

class _BoxOfficeListScreenState extends State<BoxOfficeListScreen> {
  static const double _tableWidth = 930;
  static const double _rankColumnWidth = 70;
  static const double _titleColumnWidth = 360;
  static const double _yearColumnWidth = 90;
  static const double _moneyColumnWidth = 190;

  final int _currentYear = DateTime.now().year;
  final ScrollController _horizontalScrollController = ScrollController();

  List<_BoxOfficeRow> _allRows = const [];
  bool _loading = true;

  int? _selectedYear;
  int? _selectedDecade;
  _SortableColumn _sortColumn = _SortableColumn.worldwide;
  bool _sortAscending = false;
  String? _expandedTitleKey;

  @override
  void initState() {
    super.initState();
    _selectedYear = _currentYear;
    _selectedDecade = null;
    _loadRows();
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadRows() async {
    try {
      final csvData = await rootBundle.loadString(
        'assets/data/all_boxoffice.csv',
      );
      final rows = const CsvDecoder().convert(csvData);
      final parsed = <_BoxOfficeRow>[];

      for (final row in rows.skip(1)) {
        if (row.length < 7) {
          continue;
        }

        final year = int.tryParse(row[0].toString());
        if (year == null) {
          continue;
        }

        final title = row[1].toString().trim();
        if (title.isEmpty) {
          continue;
        }

        parsed.add(
          _BoxOfficeRow(
            year: year,
            title: title,
            domestic: _parseMoney(row[2]),
            worldwide: _parseMoney(row[4]),
            imdbId: row[5].toString().trim(),
            url: row[6].toString().trim(),
          ),
        );
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _allRows = parsed;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load box office data: $e')),
      );
    }
  }

  int _parseMoney(dynamic value) {
    final digits = value.toString().replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? 0 : int.parse(digits);
  }

  String _formatMoney(int value) {
    if (value == 0) {
      return r'$0';
    }

    final withCommas = value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ',',
    );
    return r'$' + withCommas;
  }

  String _formatCompactMoney(int value) {
    if (value == 0) {
      return r'$0';
    }
    if (value >= 1000000000) {
      return r'$' + (value / 1000000000).toStringAsFixed(1) + 'B';
    }
    if (value >= 1000000) {
      return r'$' + (value / 1000000).toStringAsFixed(1) + 'M';
    }
    if (value >= 1000) {
      return r'$' + (value / 1000).toStringAsFixed(1) + 'K';
    }
    return r'$' + value.toString();
  }

  String _formatYearShort(int year) {
    final shortYear = year % 100;
    return shortYear.toString().padLeft(2, '0');
  }

  List<int> get _availableYears {
    final years = _allRows.map((r) => r.year).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    return years;
  }

  List<int> get _availableDecades {
    final decades = _allRows.map((r) => (r.year ~/ 10) * 10).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    return decades;
  }

  List<_BoxOfficeRow> get _filteredRows {
    final filtered = _displayRows.where((row) {
      final yearMatches = _selectedYear == null || row.year == _selectedYear;
      final decadeMatches =
          _selectedDecade == null || ((row.year ~/ 10) * 10) == _selectedDecade;
      return yearMatches && decadeMatches;
    }).toList();

    filtered.sort((a, b) {
      int comparison;
      switch (_sortColumn) {
        case _SortableColumn.title:
          comparison = a.title.toLowerCase().compareTo(b.title.toLowerCase());
          break;
        case _SortableColumn.worldwide:
          comparison = a.worldwide.compareTo(b.worldwide);
          break;
        case _SortableColumn.domestic:
          comparison = a.domestic.compareTo(b.domestic);
          break;
      }

      if (comparison == 0) {
        comparison = a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }

      return _sortAscending ? comparison : -comparison;
    });

    return filtered;
  }

  List<_BoxOfficeRow> get _displayRows {
    final earliestYearByReleaseRun = <String, int>{};

    for (final row in _allRows) {
      final releaseRunKey = _buildReleaseRunKey(row);
      final current = earliestYearByReleaseRun[releaseRunKey];
      if (current == null || row.year < current) {
        earliestYearByReleaseRun[releaseRunKey] = row.year;
      }
    }

    return _allRows.where((row) {
      final releaseRunKey = _buildReleaseRunKey(row);
      return row.year == earliestYearByReleaseRun[releaseRunKey];
    }).toList();
  }

  String _buildReleaseRunKey(_BoxOfficeRow row) {
    final movieKey = row.imdbId.isNotEmpty
        ? row.imdbId
        : row.title.trim().toLowerCase();
    final releaseKey = _extractReleaseKey(row.url);
    return '$movieKey::$releaseKey';
  }

  String _extractReleaseKey(String url) {
    final releaseMatch = RegExp(r'/release/(rl\d+)/').firstMatch(url);
    if (releaseMatch != null) {
      return releaseMatch.group(1)!;
    }
    final baseUrl = url.split('?').first;
    return baseUrl.isEmpty ? url : baseUrl;
  }

  String _rowKey(_BoxOfficeRow row) {
    return '${row.year}|${row.imdbId}|${row.url}';
  }

  void _onSort(_SortableColumn column) {
    setState(() {
      if (_sortColumn == column) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumn = column;
        _sortAscending = false;
      }
    });
  }

  Widget _buildSortableHeader(
    String label,
    _SortableColumn column,
    double width,
  ) {
    final isActive = _sortColumn == column;
    final icon = _sortAscending ? Icons.arrow_upward : Icons.arrow_downward;

    return SizedBox(
      width: width,
      child: InkWell(
        onTap: () => _onSort(column),
        child: Row(
          children: [
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (isActive) ...[const SizedBox(width: 4), Icon(icon, size: 16)],
          ],
        ),
      ),
    );
  }

  Future<void> _openUrl(String rawUrl) async {
    try {
      if (rawUrl.isEmpty) {
        throw 'No URL available';
      }

      var value = rawUrl;
      if (!value.startsWith(RegExp(r'https?://'))) {
        value = 'https://$value';
      }

      final uri = Uri.tryParse(value);
      if (uri == null) {
        throw 'Invalid URL';
      }

      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Could not open link')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not open link: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Box Office List')),
      drawer: const OscarsAppDrawer(selected: 'boxoffice_list'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          initialValue: _selectedYear,
                          decoration: const InputDecoration(
                            labelText: 'Year',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('All Years'),
                            ),
                            ..._availableYears.map(
                              (year) => DropdownMenuItem<int?>(
                                value: year,
                                child: Text('$year'),
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _selectedYear = value;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          initialValue: _selectedDecade,
                          decoration: const InputDecoration(
                            labelText: 'Decade',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('All Decades'),
                            ),
                            ..._availableDecades.map(
                              (decade) => DropdownMenuItem<int?>(
                                value: decade,
                                child: Text('${decade}s'),
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _selectedDecade = value;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final maxWidth = constraints.maxWidth;
                        final compactMode = maxWidth < _tableWidth;
                        final rowHorizontalPadding = compactMode ? 8.0 : 12.0;
                        final rowVerticalPadding = compactMode ? 8.0 : 10.0;

                        final rankWidth = compactMode ? 44.0 : _rankColumnWidth;
                        final yearWidth = compactMode ? 56.0 : _yearColumnWidth;
                        final titleWidth = compactMode
                            ? (maxWidth * 0.34).clamp(120.0, 180.0)
                            : _titleColumnWidth;
                        final compactMoneyWidth =
                            ((maxWidth -
                                        rankWidth -
                                        yearWidth -
                                        titleWidth -
                                        (rowHorizontalPadding * 2)) /
                                    2)
                                .clamp(95.0, 130.0);
                        final moneyWidth = compactMode
                            ? compactMoneyWidth
                            : _moneyColumnWidth;

                        final effectiveTableWidth = compactMode
                            ? rankWidth +
                                  yearWidth +
                                  titleWidth +
                                  moneyWidth +
                                  moneyWidth +
                                  (rowHorizontalPadding * 2)
                            : _tableWidth;

                        return Scrollbar(
                          controller: _horizontalScrollController,
                          thumbVisibility: true,
                          child: SingleChildScrollView(
                            controller: _horizontalScrollController,
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: effectiveTableWidth,
                              child: _filteredRows.isEmpty
                                  ? const Center(
                                      child: Text(
                                        'No box office entries match this filter.',
                                      ),
                                    )
                                  : Column(
                                      children: [
                                        Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: rowHorizontalPadding,
                                            vertical: rowVerticalPadding,
                                          ),
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.surfaceContainerHighest,
                                          child: Row(
                                            children: [
                                              SizedBox(
                                                width: rankWidth,
                                                child: const Text(
                                                  'Rank',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: yearWidth,
                                                child: const Text(
                                                  'Year',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              _buildSortableHeader(
                                                'Title',
                                                _SortableColumn.title,
                                                titleWidth,
                                              ),
                                              _buildSortableHeader(
                                                compactMode
                                                    ? 'WW'
                                                    : 'Worldwide',
                                                _SortableColumn.worldwide,
                                                moneyWidth,
                                              ),
                                              _buildSortableHeader(
                                                compactMode
                                                    ? 'Dom'
                                                    : 'Domestic',
                                                _SortableColumn.domestic,
                                                moneyWidth,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Divider(height: 1),
                                        Expanded(
                                          child: ListView.separated(
                                            itemCount: _filteredRows.length,
                                            separatorBuilder: (_, _) =>
                                                const Divider(height: 1),
                                            itemBuilder: (context, index) {
                                              final row = _filteredRows[index];
                                              final rowKey = _rowKey(row);
                                              final isExpanded =
                                                  _expandedTitleKey == rowKey;
                                              return Padding(
                                                padding: EdgeInsets.symmetric(
                                                  horizontal:
                                                      rowHorizontalPadding,
                                                  vertical: rowVerticalPadding,
                                                ),
                                                child: Row(
                                                  children: [
                                                    SizedBox(
                                                      width: rankWidth,
                                                      child: Text(
                                                        '${index + 1}',
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: yearWidth,
                                                      child: Text(
                                                        _formatYearShort(
                                                          row.year,
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: titleWidth,
                                                      child: InkWell(
                                                        onTap: () {
                                                          setState(() {
                                                            _expandedTitleKey =
                                                                isExpanded
                                                                ? null
                                                                : rowKey;
                                                          });
                                                        },
                                                        onDoubleTap: () =>
                                                            _openUrl(row.url),
                                                        child: Stack(
                                                          clipBehavior:
                                                              Clip.none,
                                                          children: [
                                                            Text(
                                                              row.title,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                color: Theme.of(
                                                                  context,
                                                                ).colorScheme.primary,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                            if (isExpanded)
                                                              Positioned(
                                                                left: 0,
                                                                top: -2,
                                                                child: Material(
                                                                  elevation: 3,
                                                                  surfaceTintColor:
                                                                      Colors
                                                                          .transparent,
                                                                  shape: RoundedRectangleBorder(
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                          6,
                                                                        ),
                                                                    side: BorderSide(
                                                                      color: Theme.of(
                                                                        context,
                                                                      ).colorScheme.outline,
                                                                      width:
                                                                          1.2,
                                                                    ),
                                                                  ),
                                                                  color: Theme.of(
                                                                    context,
                                                                  ).colorScheme.surface,
                                                                  child: ConstrainedBox(
                                                                    constraints: BoxConstraints(
                                                                      minWidth:
                                                                          titleWidth,
                                                                      maxWidth:
                                                                          titleWidth,
                                                                    ),
                                                                    child: Padding(
                                                                      padding: const EdgeInsets.symmetric(
                                                                        horizontal:
                                                                            8,
                                                                        vertical:
                                                                            6,
                                                                      ),
                                                                      child: Text(
                                                                        row.title,
                                                                        softWrap:
                                                                            true,
                                                                        style: TextStyle(
                                                                          color: Theme.of(
                                                                            context,
                                                                          ).colorScheme.primary,
                                                                          fontWeight:
                                                                              FontWeight.w600,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: moneyWidth,
                                                      child: Text(
                                                        compactMode
                                                            ? _formatCompactMoney(
                                                                row.worldwide,
                                                              )
                                                            : _formatMoney(
                                                                row.worldwide,
                                                              ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: moneyWidth,
                                                      child: Text(
                                                        compactMode
                                                            ? _formatCompactMoney(
                                                                row.domestic,
                                                              )
                                                            : _formatMoney(
                                                                row.domestic,
                                                              ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _BoxOfficeRow {
  final int year;
  final String title;
  final int domestic;
  final int worldwide;
  final String imdbId;
  final String url;

  const _BoxOfficeRow({
    required this.year,
    required this.title,
    required this.domestic,
    required this.worldwide,
    required this.imdbId,
    required this.url,
  });
}
