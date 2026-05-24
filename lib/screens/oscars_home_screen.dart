import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';

import '../models/oscar_winner.dart';
import '../providers/oscar_providers.dart';
import '../widgets/category_dropdown_widget.dart';
import '../widgets/oscar_movie_grid_widget.dart';
import '../widgets/oscars_app_drawer_widget.dart';

final _selectedYearProvider = NotifierProvider<_SelectedYearNotifier, int?>(
  _SelectedYearNotifier.new,
);

class _SelectedYearNotifier extends Notifier<int?> {
  @override
  int? build() => null;

  void set(int? value) => state = value;
}

const int kAllYears = -1;
const int kAllDecades = -1;

class _MovieSuggestion {
  const _MovieSuggestion({required this.filmId, required this.title});

  final String filmId;
  final String title;
}

final _currentOscarsProvider = Provider<AsyncValue<List<OscarWinner>>>((ref) {
  final selectedDecade = ref.watch(selectedDecadeProvider);
  return ref.watch(
    selectedDecade == kAllDecades || selectedDecade == null
        ? oscarsByDecadeProvider(kAllDecades)
        : oscarsByDecadeProvider(selectedDecade),
  );
});

List<OscarWinner> _oscarsDataOrEmpty(AsyncValue<List<OscarWinner>> value) {
  return value.when(
    data: (oscars) => oscars,
    loading: () => const <OscarWinner>[],
    error: (_, stackTrace) => const <OscarWinner>[],
  );
}

final _availableYearsProvider = Provider<List<int>>((ref) {
  final oscars = _oscarsDataOrEmpty(ref.watch(_currentOscarsProvider));
  final years = oscars.map((o) => o.yearFilm).toSet().toList();
  years.sort((a, b) => b.compareTo(a));
  return years;
});

final _canonCategoriesProvider = Provider<List<String>>((ref) {
  final oscars = _oscarsDataOrEmpty(ref.watch(_currentOscarsProvider));
  return oscars.map((o) => o.canonCategory).toSet().toList();
});

final _availableMovieSuggestionsProvider = Provider<List<_MovieSuggestion>>((
  ref,
) {
  final oscars = _oscarsDataOrEmpty(ref.watch(_currentOscarsProvider));
  final byFilmId = <String, _MovieSuggestion>{};

  for (final oscar in oscars) {
    final filmId = oscar.filmId.trim();
    final title = oscar.film.trim();
    if (filmId.isEmpty || title.isEmpty) {
      continue;
    }
    byFilmId.putIfAbsent(
      filmId,
      () => _MovieSuggestion(filmId: filmId, title: title),
    );
  }

  final suggestions = byFilmId.values.toList();
  suggestions.sort((a, b) => a.title.compareTo(b.title));
  return suggestions;
});

final _filteredOscarsProvider = Provider<List<OscarWinner>>((ref) {
  final oscars = _oscarsDataOrEmpty(ref.watch(_currentOscarsProvider));
  final selectedDecade = ref.watch(selectedDecadeProvider);
  final selectedCategory = ref.watch(_selectedCategoryProvider);
  final showOnlyWinners = ref.watch(_showOnlyWinnersProvider);
  final selectedYear = ref.watch(_selectedYearProvider);
  final selectedMovieId = ref.watch(_selectedMovieIdProvider)?.trim();
  final selectedMovieTitle = ref.watch(_selectedMovieTitleProvider)?.trim();
  final normalizedMovieTitle = selectedMovieTitle?.toLowerCase();

  final filtered = oscars.where((oscar) {
    final decadeMatch = selectedDecade == kAllDecades || selectedDecade == null
        ? true
        : (oscar.yearFilm ~/ 10) * 10 == selectedDecade;
    final yearMatch = selectedYear == null || oscar.yearFilm == selectedYear;
    final movieMatch = selectedMovieId != null && selectedMovieId.isNotEmpty
        ? oscar.filmId == selectedMovieId
        : normalizedMovieTitle == null ||
              normalizedMovieTitle.isEmpty ||
              oscar.film.toLowerCase().contains(normalizedMovieTitle);
    if (selectedCategory == null) {
      return decadeMatch &&
          yearMatch &&
          movieMatch &&
          (showOnlyWinners ? oscar.winner == true : true);
    }
    if (selectedCategory == '__ACTING__') {
      return decadeMatch &&
          yearMatch &&
          movieMatch &&
          oscar.className?.toLowerCase() == 'acting' &&
          (showOnlyWinners ? oscar.winner == true : true);
    }
    return decadeMatch &&
        yearMatch &&
        movieMatch &&
        oscar.canonCategory == selectedCategory &&
        (showOnlyWinners ? oscar.winner == true : true);
  }).toList();

  filtered.sort((a, b) {
    final yearCompare = b.yearFilm.compareTo(a.yearFilm);
    if (yearCompare != 0) return yearCompare;

    final categoryCompare = a.canonCategory.compareTo(b.canonCategory);
    if (categoryCompare != 0) return categoryCompare;

    final nameCompare = a.name.compareTo(b.name);
    if (nameCompare != 0) return nameCompare;

    return a.film.compareTo(b.film);
  });

  return filtered;
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDecade = ref.watch(selectedDecadeProvider);
    final availableDecadesAsync = ref.watch(availableDecadesProvider);
    final currentOscarsAsync = ref.watch(_currentOscarsProvider);
    final availableYears = ref.watch(_availableYearsProvider);
    final canonCategories = ref.watch(_canonCategoriesProvider);
    final availableMovieSuggestions = ref.watch(
      _availableMovieSuggestionsProvider,
    );
    final filteredOscars = ref.watch(_filteredOscarsProvider);
    final selectedCategory = ref.watch(_selectedCategoryProvider);
    final selectedMovieTitle = ref.watch(_selectedMovieTitleProvider);
    final showOnlyWinners = ref.watch(_showOnlyWinnersProvider);
    final selectedYear = ref.watch(_selectedYearProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Oscar Nominations',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.normal),
        ),
        centerTitle: false,
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        toolbarHeight: 60,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu, size: 20),
            padding: const EdgeInsets.all(8),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        actions: [
          availableDecadesAsync.when(
            data: (decades) {
              final sortedDecades = [...decades]
                ..sort((a, b) => b.compareTo(a));
              return PopupMenuButton<int>(
                onSelected: (decade) {
                  ref
                      .read(selectedDecadeProvider.notifier)
                      .set(decade == kAllDecades ? kAllDecades : decade);
                },
                itemBuilder: (context) {
                  final items = <PopupMenuEntry<int>>[];
                  items.add(
                    PopupMenuItem<int>(
                      value: kAllDecades,
                      child: Text(
                        'All Decades${(selectedDecade == kAllDecades || selectedDecade == null) ? '  ✓' : ''}',
                        style: TextStyle(
                          fontWeight:
                              selectedDecade == kAllDecades ||
                                  selectedDecade == null
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  );
                  items.add(const PopupMenuDivider());
                  for (final decade in sortedDecades) {
                    items.add(
                      PopupMenuItem<int>(
                        value: decade,
                        child: Text(
                          '${decade}s${decade == selectedDecade ? '  ✓' : ''}',
                          style: TextStyle(
                            fontWeight: decade == selectedDecade
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    );
                  }
                  return items;
                },
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        selectedDecade == kAllDecades || selectedDecade == null
                            ? 'All Decades'
                            : '${selectedDecade}s',
                        style: const TextStyle(
                          fontWeight: FontWeight.normal,
                          fontSize: 12,
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down),
                    ],
                  ),
                ),
              );
            },
            loading: () => const CircularProgressIndicator(),
            error: (error, stack) => const Icon(Icons.error),
          ),
          PopupMenuButton<int>(
            onSelected: (year) {
              if (year == kAllYears) {
                ref.read(_selectedYearProvider.notifier).set(null);
              } else {
                ref.read(_selectedYearProvider.notifier).set(year);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<int>(
                value: kAllYears,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'All Years',
                    style: TextStyle(
                      fontWeight: selectedYear == null
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                  trailing: selectedYear == null
                      ? Icon(
                          Icons.check,
                          color: Theme.of(context).colorScheme.primary,
                          size: 16,
                        )
                      : null,
                ),
              ),
              const PopupMenuDivider(),
              ...availableYears.map(
                (year) => PopupMenuItem<int>(
                  value: year,
                  height: 14,
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      year.toString(),
                      style: TextStyle(
                        fontWeight: year == selectedYear
                            ? FontWeight.bold
                            : FontWeight.normal,
                        fontSize: 14,
                      ),
                    ),
                    trailing: year == selectedYear
                        ? Icon(
                            Icons.check,
                            color: Theme.of(context).colorScheme.primary,
                            size: 16,
                          )
                        : null,
                  ),
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.all(4.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    selectedYear == null
                        ? 'All Years'
                        : selectedYear.toString(),
                    style: const TextStyle(
                      fontWeight: FontWeight.normal,
                      fontSize: 12,
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
        ],
      ),
      drawer: const OscarsAppDrawer(selected: 'home'),
      body: Column(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Expanded(
                      child: CategoryDropdownWidget(
                        selectedCategory: selectedCategory == '__ACTING__'
                            ? '__ACTING__'
                            : canonCategories.contains(selectedCategory)
                            ? selectedCategory
                            : null,
                        categoryList: canonCategories,
                        onChanged: (value) {
                          ref
                              .read(_selectedCategoryProvider.notifier)
                              .set(value);
                        },
                        hintText: 'Filter by category',
                        showAllOscars: false,
                        actingCategoriesValue: '__ACTING__',
                      ),
                    ),
                    const SizedBox(width: 16),
                    Row(
                      children: [
                        const Text('Winners only'),
                        Switch(
                          value: showOnlyWinners,
                          onChanged: (value) {
                            ref
                                .read(_showOnlyWinnersProvider.notifier)
                                .set(value);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 2,
                ),
                child: TypeAheadField<_MovieSuggestion>(
                  debounceDuration: const Duration(milliseconds: 150),
                  suggestionsCallback: (pattern) {
                    final query = pattern.trim().toLowerCase();
                    if (query.isEmpty) {
                      return const <_MovieSuggestion>[];
                    }
                    return availableMovieSuggestions
                        .where(
                          (movie) => movie.title.toLowerCase().contains(query),
                        )
                        .take(20)
                        .toList();
                  },
                  builder: (context, controller, focusNode) {
                    final desired = selectedMovieTitle ?? '';
                    if (controller.text != desired) {
                      controller.value = TextEditingValue(
                        text: desired,
                        selection: TextSelection.collapsed(
                          offset: desired.length,
                        ),
                      );
                    }
                    return TextField(
                      controller: controller,
                      focusNode: focusNode,
                      onChanged: (value) {
                        ref.read(_selectedMovieIdProvider.notifier).set(null);
                        ref
                            .read(_selectedMovieTitleProvider.notifier)
                            .set(value.trim().isEmpty ? null : value);
                      },
                      decoration: InputDecoration(
                        hintText: 'Movie Lookup',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixIcon: desired.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  ref
                                      .read(_selectedMovieIdProvider.notifier)
                                      .set(null);
                                  ref
                                      .read(
                                        _selectedMovieTitleProvider.notifier,
                                      )
                                      .set(null);
                                  controller.clear();
                                },
                              )
                            : null,
                      ),
                    );
                  },
                  itemBuilder: (context, suggestion) =>
                      ListTile(title: Text(suggestion.title)),
                  onSelected: (suggestion) {
                    ref
                        .read(_selectedMovieIdProvider.notifier)
                        .set(suggestion.filmId);
                    ref
                        .read(_selectedMovieTitleProvider.notifier)
                        .set(suggestion.title);
                  },
                  emptyBuilder: (context) => const SizedBox.shrink(),
                  hideOnEmpty: true,
                ),
              ),
            ],
          ),
          Expanded(
            child: currentOscarsAsync.when(
              data: (_) {
                if (filteredOscars.isEmpty) {
                  final dbService = ref.read(databaseServiceProvider);
                  final isDatabaseEmpty = dbService.isEmpty;

                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isDatabaseEmpty ? Icons.inbox : Icons.filter_alt_off,
                          size: 64,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          isDatabaseEmpty
                              ? 'No Oscar data loaded'
                              : 'No nominees found for this category, year, and decade',
                          style: Theme.of(context).textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                        if (isDatabaseEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Go to Settings to load Oscar data from CSV',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.outline,
                                ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () =>
                                Navigator.pushNamed(context, '/settings'),
                            icon: const Icon(Icons.settings),
                            label: const Text('Go to Settings'),
                          ),
                        ],
                      ],
                    ),
                  );
                }

                return OscarMovieGrid(oscars: filteredOscars);
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error,
                      size: 64,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 16),
                    Text('Error loading Oscar data: $error'),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref.refresh(
                        oscarsByDecadeProvider(selectedDecade ?? 2020),
                      ),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final priorityCategories = [
  'ACTOR IN A LEADING ROLE',
  'ACTOR IN A SUPPORTING ROLE',
  'ACTRESS IN A LEADING ROLE',
  'ACTRESS IN A SUPPORTING ROLE',
  'DIRECTOR',
  'BEST PICTURE',
  'CINEMATOGRAPHY',
  'WRITING (Adapted Screenplay)',
  'WRITING (Original Screenplay)',
];
final selectedCategoriesProvider =
    NotifierProvider<_SelectedCategoriesNotifier, List<String>>(
      _SelectedCategoriesNotifier.new,
    );

class _SelectedCategoriesNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => [];

  void set(List<String> value) => state = value;
}

final _selectedCategoryProvider =
    NotifierProvider<_SelectedCategoryNotifier, String?>(
      _SelectedCategoryNotifier.new,
    );

class _SelectedCategoryNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? value) => state = value;
}

final _showOnlyWinnersProvider =
    NotifierProvider<_ShowOnlyWinnersNotifier, bool>(
      _ShowOnlyWinnersNotifier.new,
    );

class _ShowOnlyWinnersNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void toggle() => state = !state;
  void set(bool value) => state = value;
}

final _selectedMovieIdProvider =
    NotifierProvider<_SelectedMovieIdNotifier, String?>(
      _SelectedMovieIdNotifier.new,
    );

class _SelectedMovieIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? value) => state = value;
}

final _selectedMovieTitleProvider =
    NotifierProvider<_SelectedMovieTitleNotifier, String?>(
      _SelectedMovieTitleNotifier.new,
    );

class _SelectedMovieTitleNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? value) => state = value;
}
