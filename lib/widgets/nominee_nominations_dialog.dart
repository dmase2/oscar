import 'package:flutter/material.dart';
import 'package:oscars/design_system/components/oscar_button.dart';
import 'package:oscars/design_system/tokens.dart';
import 'package:oscars/models/oscar_winner.dart';
import 'package:oscars/services/database_service.dart';
import 'package:oscars/services/nominee_nominations_service.dart';
import 'package:oscars/widgets/summary_chip_widget.dart';

class NomineeNominationsDialog extends StatefulWidget {
  final String nominee;
  final String nomineeId;
  final String? categoryFilter; // Add category filter

  const NomineeNominationsDialog({
    super.key,
    required this.nominee,
    required this.nomineeId,
    this.categoryFilter, // Optional category filter
  });

  @override
  State<NomineeNominationsDialog> createState() =>
      _NomineeNominationsDialogState();
}

class _NomineeNominationsDialogState extends State<NomineeNominationsDialog> {
  late final ScrollController _scrollController;
  late final List<OscarWinner> _movies;
  late final int _displayNominations;
  late final int _displayWins;
  late final int _displaySpecialAwards;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    // Use indexed query — returns only records for this nominee (avoids 12k scan).
    final allWinners = DatabaseService.instance
        .getOscarWinnersContainingNomineeId(widget.nomineeId);

    final stats = NomineeNominationsService.getNomineeNominations(
      allWinners,
      widget.nomineeId,
    );

    _movies = allWinners.where((w) {
      if (widget.categoryFilter == null) return true;
      if (widget.categoryFilter == 'ALL_ACTING') {
        return w.className?.toLowerCase() == 'acting';
      }
      return w.canonCategory == widget.categoryFilter;
    }).toList();

    if (widget.categoryFilter != null) {
      final regularNominations = _movies
          .where((m) => m.className?.toLowerCase() != 'special')
          .toList();
      final specialAwardsList = _movies
          .where((m) => m.className?.toLowerCase() == 'special')
          .toList();

      final nominationPairs = <String>{};
      final winPairs = <String>{};
      for (final movie in regularNominations) {
        final key = '${movie.canonCategory}|${movie.yearFilm}|${movie.filmId}';
        nominationPairs.add(key);
        if (movie.winner) winPairs.add(key);
      }

      _displayNominations = nominationPairs.length;
      _displayWins = winPairs.length;
      _displaySpecialAwards = specialAwardsList.length;
    } else {
      _displayNominations = stats.nominations;
      _displayWins = stats.wins;
      _displaySpecialAwards = stats.specialAwards;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.8,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                widget.categoryFilter != null
                    ? widget.categoryFilter == 'ALL_ACTING'
                          ? 'Acting Nominations for ${widget.nominee}'
                          : '${widget.categoryFilter} Nominations for ${widget.nominee}'
                    : 'All Nominations for ${widget.nominee}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,

              children: [
                SummaryChip(
                  label: 'Noms',
                  count: _displayNominations,
                  color: OscarDesignTokens.info,
                ),
                SummaryChip(
                  label: 'Wins',
                  count: _displayWins,
                  color: OscarDesignTokens.oscarGoldDark,
                ),
                SummaryChip(
                  label: 'Special',
                  count: _displaySpecialAwards,
                  color: OscarDesignTokens.special,
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(),
            Expanded(
              child: Scrollbar(
                thumbVisibility: true,
                controller: _scrollController,
                child: ListView.builder(
                  controller: _scrollController,
                  itemCount: _movies.length,
                  itemBuilder: (context, idx) {
                    final m = _movies[idx];
                    return ListTile(
                      title: Text(
                        m.film,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 2,
                      ),
                      subtitle: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${m.yearFilm} - ${m.category}',
                            overflow: TextOverflow.ellipsis,
                            maxLines: 2,
                          ),
                          const SizedBox(width: 8),
                          if (m.winner) const Text('🏆'),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OscarButton(
                  variant: OscarButtonVariant.secondary,
                  onPressed: () => Navigator.pop(context),
                  text: 'Close',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
