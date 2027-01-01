import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/oscar_winner.dart';
import '../services/database_service.dart';
import '../services/nomination_tally.dart';
import '../widgets/category_dropdown_widget.dart';
import '../widgets/nominee_nominations_dialog.dart';
import '../widgets/oscars_app_drawer_widget.dart';

/// Provider for the currently selected category filter.
final _selectedCategoryProvider =
    NotifierProvider<_SelectedCategoryNotifier, String?>(
      _SelectedCategoryNotifier.new,
    );

class _SelectedCategoryNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? value) => state = value;
}

/// Displays Oscar statistics with category and group filtering.
class StatisticsScreen extends ConsumerStatefulWidget {
  /// What to count; the whole database when null. Passed in by tests.
  final List<OscarWinner>? nominations;

  const StatisticsScreen({super.key, this.nominations});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  late final List<OscarWinner> _nominations =
      widget.nominations ?? DatabaseService.instance.getAllOscarWinners();

  late final Map<String, List<OscarWinner>> _byCategory = () {
    final out = <String, List<OscarWinner>>{};
    for (final n in _nominations) {
      if (n.nomineeId.trim().isNotEmpty) (out[n.canonCategory] ??= []).add(n);
    }
    return out;
  }();
  late final List<String> _categoryList = _byCategory.keys.toList();

  // Counted once each, when first shown.
  late final List<PersonTally> _overall = tallyPeople(_nominations);
  late final List<PersonTally> _acting = tallyPeople(
    _nominations.where((n) => n.className?.toLowerCase() == 'acting'),
  );
  final _categoryTallies = <String, List<PersonTally>>{};

  /// Includes sci-tech awards, which have categories of their own but don't
  /// count toward the overall totals.
  List<PersonTally> _inCategory(String category) =>
      _categoryTallies[category] ??= tallyPeople(
        _byCategory[category] ?? const [],
        includeSciTech: true,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedCategory = ref.watch(_selectedCategoryProvider);

    final categoryList = _categoryList;

    return Scaffold(
      appBar: AppBar(
        title: Text('Oscar Statistics', style: theme.textTheme.titleLarge),
        backgroundColor: theme.colorScheme.inversePrimary,
        toolbarHeight: 60,
      ),
      drawer: const OscarsAppDrawer(selected: 'statistics'),
      backgroundColor: theme.colorScheme.surface,
      body: Column(
        children: [
          CategoryDropdownWidget(
            selectedCategory: selectedCategory,
            categoryList: categoryList,
            onChanged: (value) {
              ref.read(_selectedCategoryProvider.notifier).set(value);
            },
            hintText: 'Filter by category',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (selectedCategory == 'ALL_OSCARS') ...[
                  _buildTopSection(
                    context,
                    theme,
                    'Top Oscar Nominees (All Categories)',
                    _overall,
                    'nominations',
                    categoryFilter: null, // All categories, no filter
                  ),
                  const SizedBox(height: 24),
                  _buildTopSection(
                    context,
                    theme,
                    'Top Oscar Winners (All Categories)',
                    _overall,
                    'wins',
                    categoryFilter: null, // All categories, no filter
                  ),
                ] else if (selectedCategory == 'ALL_ACTING') ...[
                  _buildTopSection(
                    context,
                    theme,
                    'Top Acting Nominees',
                    _acting,
                    'nominations',
                    categoryFilter: 'ALL_ACTING', // Special acting filter
                  ),
                  const SizedBox(height: 24),
                  _buildTopSection(
                    context,
                    theme,
                    'Top Acting Winners',
                    _acting,
                    'wins',
                    categoryFilter: 'ALL_ACTING', // Special acting filter
                  ),
                ] else ...[
                  Text(
                    'Top Nominees and Winners by Category',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  for (final cat in categoryList)
                    if (selectedCategory == cat ||
                        selectedCategory == null && _inCategory(cat).isNotEmpty)
                      _buildCategorySection(
                        context,
                        theme,
                        cat,
                        _inCategory(cat),
                        selectedCategory == null ? 10 : 5,
                      ),
                  if (selectedCategory == null) ...[
                    const SizedBox(height: 24),
                    _buildTopSection(
                      context,
                      theme,
                      'Overall Top Nominees',
                      _overall,
                      'nominations',
                      categoryFilter: null, // Overall stats, no filter
                    ),
                    const SizedBox(height: 24),
                    _buildTopSection(
                      context,
                      theme,
                      'Overall Top Winners',
                      _overall,
                      'wins',
                      categoryFilter: null, // Overall stats, no filter
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Builds a section for a single category, showing top nominees and winners.
  Widget _buildCategorySection(
    BuildContext context,
    ThemeData theme,
    String category,
    List<PersonTally> people,
    int topCount,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(
            category,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        if (people.isEmpty)
          const Text('No people are nominated by name in this category.')
        else ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 2),
            child: Text(
              'Top Nominations:',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          ..._getTopWithTies(people, 'nominations', topCount).map(
            (p) =>
                _buildNomineeEntry(context, theme, p, 'nominations', category),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 2),
            child: Text(
              'Top Winners:',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          ..._getTopWithTies(
            people,
            'wins',
            topCount,
          ).map((p) => _buildNomineeEntry(context, theme, p, 'wins', category)),
        ],
      ],
    );
  }

  static int _count(PersonTally person, String type) =>
      type == 'wins' ? person.wins : person.nominations;

  /// Builds a nominee row that opens their nominations.
  Widget _buildNomineeEntry(
    BuildContext context,
    ThemeData theme,
    PersonTally person,
    String type,
    String? categoryFilter,
  ) {
    return InkWell(
      onTap: () => showDialog(
        context: context,
        builder: (context) => NomineeNominationsDialog(
          nominee: person.name,
          nomineeId: person.id,
          categoryFilter: categoryFilter,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.0),
        child: Text(
          '${person.name}: ${_count(person, type)} $type',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }

  /// Returns the top [n] people, including ties at the cutoff. People with
  /// none are left out.
  List<PersonTally> _getTopWithTies(
    List<PersonTally> people,
    String type,
    int n,
  ) {
    final sorted =
        people.where((p) => p.name.isNotEmpty && _count(p, type) > 0).toList()
          ..sort((a, b) {
            final byCount = _count(b, type).compareTo(_count(a, type));
            return byCount != 0 ? byCount : a.name.compareTo(b.name);
          });
    if (sorted.length <= n) return sorted;
    final cutoff = _count(sorted[n - 1], type);
    return sorted.takeWhile((p) => _count(p, type) >= cutoff).toList();
  }

  /// Builds a section for top nominees or winners.
  Widget _buildTopSection(
    BuildContext context,
    ThemeData theme,
    String title,
    List<PersonTally> people,
    String type, {
    String? categoryFilter, // Add optional named category filter
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onSurface,
          ),
        ),
        ..._getTopWithTies(people, type, 10).map(
          (p) => _buildNomineeEntry(context, theme, p, type, categoryFilter),
        ),
      ],
    );
  }
}
