import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:oscars/design_system/design_system.dart';
import 'package:oscars/widgets/omdb_info_box_widget.dart';
import 'package:oscars/widgets/oscar_detail_widget.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/oscar_winner.dart';
import '../providers/oscar_providers.dart';
import '../screens/oscar_person_lookup_screen.dart';
import '../services/poster_service.dart';
import '../utils/nominee_parser.dart';
import '../widgets/oscars_app_drawer_widget.dart';
import '../widgets/poster_image_widget.dart';
import '../widgets/summary_chip_widget.dart';

class MovieDetailScreen extends StatelessWidget {
  final OscarWinner oscar;
  final List<OscarWinner>? allOscars;
  final int? currentIndex;

  const MovieDetailScreen({
    super.key,
    required this.oscar,
    this.allOscars,
    this.currentIndex,
  });

  Future<void> _showLinkOptions(
    BuildContext context,
    String nomineeName,
    String nomineeId,
  ) async {
    return showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Open $nomineeName in:'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.movie, color: Colors.orange),
                title: const Text('IMDb'),
                subtitle: const Text('Internet Movie Database'),
                onTap: () async {
                  Navigator.of(context).pop();
                  try {
                    // Construct IMDb URL - IDs should already be in correct format
                    String imdbUrl;
                    if (nomineeId.startsWith('nm')) {
                      // Person ID
                      imdbUrl = 'https://www.imdb.com/name/$nomineeId';
                    } else if (nomineeId.startsWith('tt')) {
                      // Title ID
                      imdbUrl = 'https://www.imdb.com/title/$nomineeId';
                    } else {
                      // Fallback: assume person ID
                      imdbUrl = 'https://www.imdb.com/name/nm$nomineeId';
                    }

                    final url = Uri.parse(imdbUrl);
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Could not open IMDb: $e')),
                      );
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.public, color: Colors.blue),
                title: const Text('Wikipedia'),
                subtitle: const Text('Wikipedia article'),
                onTap: () async {
                  Navigator.of(context).pop();
                  try {
                    // Create Wikipedia search URL with the nominee name
                    final encodedName = Uri.encodeComponent(nomineeName);
                    final wikipediaUrl =
                        'https://en.wikipedia.org/wiki/$encodedName';

                    final url = Uri.parse(wikipediaUrl);
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Could not open Wikipedia: $e')),
                      );
                    }
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          oscar.film,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      drawer: const OscarsAppDrawer(),
      body: GestureDetector(
        onHorizontalDragEnd: (details) {
          if (allOscars != null && currentIndex != null) {
            // Swipe left to go to next
            if (details.primaryVelocity != null &&
                details.primaryVelocity! < 0 &&
                currentIndex! < allOscars!.length - 1) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => MovieDetailScreen(
                    oscar: allOscars![currentIndex! + 1],
                    allOscars: allOscars,
                    currentIndex: currentIndex! + 1,
                  ),
                ),
              );
            }
            // Swipe right to go to previous
            if (details.primaryVelocity != null &&
                details.primaryVelocity! > 0 &&
                currentIndex! > 0) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => MovieDetailScreen(
                    oscar: allOscars![currentIndex! - 1],
                    allOscars: allOscars,
                    currentIndex: currentIndex! - 1,
                  ),
                ),
              );
            }
          }
        },
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left, size: 40),
                          tooltip: 'Previous',
                          onPressed:
                              (allOscars != null &&
                                  currentIndex != null &&
                                  currentIndex! > 0)
                              ? () {
                                  Navigator.pushReplacement(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => MovieDetailScreen(
                                        oscar: allOscars![currentIndex! - 1],
                                        allOscars: allOscars,
                                        currentIndex: currentIndex! - 1,
                                      ),
                                    ),
                                  );
                                }
                              : null,
                        ),
                        Expanded(
                          child: Center(
                            child: Hero(
                              tag:
                                  'poster_${oscar.film}_${oscar.yearFilm}_${oscar.name}_${oscar.hashCode}',
                              child: Container(
                                width: 200,
                                height: 300,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHighest,
                                ),
                                child: GestureDetector(
                                  child: PosterImageWidget(
                                    oscar: oscar,
                                    quality: PosterQuality.detail,
                                  ),
                                  onTap: () =>
                                      showOmdbInfoDialog(context, oscar),
                                ),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right, size: 40),
                          tooltip: 'Next',
                          onPressed:
                              (allOscars != null &&
                                  currentIndex != null &&
                                  currentIndex! < allOscars!.length - 1)
                              ? () {
                                  Navigator.pushReplacement(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => MovieDetailScreen(
                                        oscar: allOscars![currentIndex! + 1],
                                        allOscars: allOscars,
                                        currentIndex: currentIndex! + 1,
                                      ),
                                    ),
                                  );
                                }
                              : null,
                        ),
                      ],
                    ),

                    OscarDetailSection(oscar: oscar),

                    // Display Box Office info
                    if (oscar.className?.toLowerCase() != 'special') ...[
                      Text(
                        'All Nominations for this Movie:',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                      ),
                      // --- NOMINATIONS SUMMARY + LIST ---
                      Consumer(
                        builder: (context, ref, _) {
                          final allOscarsAsync = ref.watch(oscarDataProvider);
                          return allOscarsAsync.when(
                            data: (allOscarsData) {
                              // Compute nominations list once — shared by chips and list.
                              final nominations = allOscarsData
                                  .where(
                                    (o) =>
                                        o.film.trim().toLowerCase() ==
                                            oscar.film.trim().toLowerCase() &&
                                        o.filmId == oscar.filmId,
                                  )
                                  .toList();
                              final wins = nominations
                                  .where((n) => n.winner)
                                  .length;
                              final specialAwards = nominations
                                  .where(
                                    (n) =>
                                        n.className?.toLowerCase() == 'special',
                                  )
                                  .length;
                              return Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12.0,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        SummaryChip(
                                          label: 'Nominations',
                                          count: nominations.length,
                                          color: OscarDesignTokens.info,
                                        ),
                                        SummaryChip(
                                          label: 'Wins',
                                          count: wins,
                                          color:
                                              OscarDesignTokens.oscarGoldDark,
                                        ),
                                        SummaryChip(
                                          label: 'Special',
                                          count: specialAwards,
                                          color: OscarDesignTokens.special,
                                        ),
                                      ],
                                    ),
                                  ),
                                  ListView.separated(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    itemCount: nominations.length,
                                    separatorBuilder: (_, _) => const Divider(),
                                    itemBuilder: (context, index) {
                                      final nomination = nominations[index];
                                      final isOriginalSong = nomination
                                          .canonCategory
                                          .toUpperCase()
                                          .contains('ORIGINAL SONG');

                                      // Parse nominees to get all nominee info
                                      final nominees =
                                          NomineeParser.parseNominees(
                                            nomination.nominee,
                                            nomination.nomineeId,
                                          );

                                      return Card(
                                        margin: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        elevation: 2,
                                        child: Padding(
                                          padding: const EdgeInsets.all(5.0),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              // Category header
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      isOriginalSong
                                                          ? '${nomination.category}: ${nomination.name}'
                                                          : nomination.category,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .titleSmall
                                                          ?.copyWith(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                    ),
                                                  ),
                                                  if (nomination.winner)
                                                    const Text('🏆'),
                                                  const SizedBox(width: 8),
                                                ],
                                              ),

                                              // Individual nominees
                                              if (nominees.isNotEmpty) ...[
                                                const SizedBox(height: 8),
                                                ...nominees.map((nominee) {
                                                  final nomineeName =
                                                      nominee['name'] ??
                                                      'Unknown';
                                                  final nomineeId =
                                                      nominee['id'] ?? '';

                                                  return Container(
                                                    margin:
                                                        const EdgeInsets.symmetric(
                                                          vertical: 2,
                                                        ),
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 6,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: Theme.of(
                                                        context,
                                                      ).colorScheme.surface,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            8,
                                                          ),
                                                      border: Border.all(
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .outline
                                                            .withOpacity(0.3),
                                                      ),
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        Icon(
                                                          Icons.person,
                                                          size: 18,
                                                          color: Theme.of(
                                                            context,
                                                          ).colorScheme.primary,
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Expanded(
                                                          child: GestureDetector(
                                                            onTap:
                                                                nomineeId
                                                                    .isNotEmpty
                                                                ? () => _showLinkOptions(
                                                                    context,
                                                                    nomineeName,
                                                                    nomineeId,
                                                                  )
                                                                : null,
                                                            child: Text(
                                                              nomineeName,
                                                              style: Theme.of(context)
                                                                  .textTheme
                                                                  .bodyLarge
                                                                  ?.copyWith(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w500,
                                                                    color:
                                                                        nomineeId
                                                                            .isNotEmpty
                                                                        ? Colors
                                                                              .blue
                                                                        : null,
                                                                    decoration:
                                                                        nomineeId
                                                                            .isNotEmpty
                                                                        ? TextDecoration
                                                                              .underline
                                                                        : null,
                                                                  ),
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        if (nomineeId
                                                            .isNotEmpty)
                                                          OutlinedButton.icon(
                                                            onPressed: () {
                                                              Navigator.push(
                                                                context,
                                                                MaterialPageRoute(
                                                                  builder:
                                                                      (
                                                                        context,
                                                                      ) => OscarPersonLookupScreen(
                                                                        initialNomineeId:
                                                                            nomineeId,
                                                                      ),
                                                                ),
                                                              );
                                                            },
                                                            label: const Text(
                                                              'Nominations',
                                                              style: TextStyle(
                                                                fontSize: 12,
                                                              ),
                                                            ),
                                                            style: OutlinedButton.styleFrom(
                                                              padding:
                                                                  const EdgeInsets.symmetric(
                                                                    horizontal:
                                                                        12,
                                                                    vertical: 6,
                                                                  ),
                                                              minimumSize:
                                                                  Size.zero,
                                                              tapTargetSize:
                                                                  MaterialTapTargetSize
                                                                      .shrinkWrap,
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  );
                                                }),
                                              ] else ...[
                                                // Fallback for nominations without parsed nominees
                                                Row(
                                                  children: [
                                                    Icon(
                                                      Icons.person,
                                                      size: 16,
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .onSurface
                                                          .withOpacity(0.6),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        isOriginalSong
                                                            ? 'Song nominees'
                                                            : nomination.name,
                                                        style: Theme.of(
                                                          context,
                                                        ).textTheme.bodyMedium,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              );
                            },
                            loading: () => const Column(
                              children: [
                                SizedBox(height: 40),
                                Padding(
                                  padding: EdgeInsets.all(16.0),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                              ],
                            ),
                            error: (error, stack) => const Padding(
                              padding: EdgeInsets.all(16.0),
                              child: Text('No nominations found.'),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // Navigation buttons are now next to the poster
          ],
        ),
      ),
    );
  }
}
