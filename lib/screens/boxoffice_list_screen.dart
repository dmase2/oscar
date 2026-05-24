import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/oscars_app_drawer_widget.dart';

class BoxOfficeListScreen extends StatefulWidget {
  const BoxOfficeListScreen({super.key});

  @override
  State<BoxOfficeListScreen> createState() => _BoxOfficeListScreenState();
}

class _BoxOfficeListScreenState extends State<BoxOfficeListScreen> {
  final int _currentYear = DateTime.now().year;
  List<_BoxOfficeRow> _allRows = const [];
  bool _loading = true;

  int? _selectedYear;
  int? _selectedDecade;

  @override
  void initState() {
    super.initState();
    _selectedYear = _currentYear;
    _selectedDecade = null;
    _loadRows();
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
            foreign: _parseMoney(row[3]),
            worldwide: _parseMoney(row[4]),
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
      return '40';
    }

    final withCommas = value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ',',
    );
    return '4$withCommas';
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
    final filtered = _allRows.where((row) {
      final yearMatches = _selectedYear == null || row.year == _selectedYear;
      final decadeMatches =
          _selectedDecade == null || ((row.year ~/ 10) * 10) == _selectedDecade;
      return yearMatches && decadeMatches;
    }).toList();

    filtered.sort((a, b) {
      final worldCompare = b.worldwide.compareTo(a.worldwide);
      if (worldCompare != 0) {
        return worldCompare;
      }
      return a.title.compareTo(b.title);
    });

    return filtered;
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
                    child: _filteredRows.isEmpty
                        ? const Center(
                            child: Text(
                              'No box office entries match this filter.',
                            ),
                          )
                        : ListView.builder(
                            itemCount: _filteredRows.length,
                            itemBuilder: (context, index) {
                              final row = _filteredRows[index];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      InkWell(
                                        onTap: () => _openUrl(row.url),
                                        child: Text(
                                          row.title,
                                          style: TextStyle(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.primary,
                                            fontWeight: FontWeight.w700,
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text('Year: ${row.year}'),
                                      Text(
                                        'Worldwide: ${_formatMoney(row.worldwide)}',
                                      ),
                                      Text(
                                        'Domestic: ${_formatMoney(row.domestic)}',
                                      ),
                                      Text(
                                        'Foreign: ${_formatMoney(row.foreign)}',
                                      ),
                                    ],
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
  final int foreign;
  final int worldwide;
  final String url;

  const _BoxOfficeRow({
    required this.year,
    required this.title,
    required this.domestic,
    required this.foreign,
    required this.worldwide,
    required this.url,
  });
}
