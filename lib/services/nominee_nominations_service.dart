import '../models/nominee.dart';
import '../models/oscar_winner.dart';
import '../services/database_service.dart';
import 'nomination_tally.dart';

/// Nomination statistics for a nominee, and nominee lookups.
class NomineeNominationsService {
  /// Nominations and wins follow `nomination_tally.dart`. Special awards are
  /// unique (category, year) pairs of honorary and sci-tech awards.
  static ({int nominations, int wins, int specialAwards}) getNomineeNominations(
    List<OscarWinner> allWinners,
    String nomineeId,
  ) {
    final own = allWinners
        .where(
          (w) => w.nomineeId
              .split(RegExp('[|,]'))
              .map((n) => n.trim())
              .contains(nomineeId),
        )
        .toList();
    final counts = countNominations(own);
    final specialAwards = {
      for (final n in own)
        if (isSpecialAward(n) || isSciTechAward(n))
          '${n.category.trim().toLowerCase()}|${n.yearFilm}',
    };
    return (
      nominations: counts.nominations,
      wins: counts.wins,
      specialAwards: specialAwards.length,
    );
  }

  /// Get all nominees from ObjectBox
  static List<Nominee> getAllNominees() {
    final db = DatabaseService.instance;
    return db.getAllNominees();
  }

  /// Get nominee by ID from ObjectBox
  static Nominee? getNomineeById(String nomineeId) {
    final db = DatabaseService.instance;
    return db.getNomineeById(nomineeId);
  }

  /// Get nominees by name from ObjectBox
  static List<Nominee> getNomineesByName(String name) {
    final db = DatabaseService.instance;
    return db.getNomineesByName(name);
  }
}
