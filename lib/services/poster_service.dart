import '../models/poster_cache_entry.dart';
import '../objectbox.g.dart';
import 'database_service.dart';
import 'tmdb_service.dart';

enum PosterQuality { thumbnail, detail }

class PosterService {
  static String _cacheKey(String movieTitle, int year, PosterQuality quality) {
    return '${movieTitle}_${year}_${quality.name}';
  }

  static TmdbPosterSize _tmdbSizeForQuality(PosterQuality quality) {
    switch (quality) {
      case PosterQuality.detail:
        return TmdbPosterSize.detail;
      case PosterQuality.thumbnail:
        return TmdbPosterSize.thumbnail;
    }
  }

  static Future<String?> getPosterUrl(
    String movieTitle,
    int year,
    String imdbId, {
    PosterQuality quality = PosterQuality.thumbnail,
  }) async {
    final cacheKey = _cacheKey(movieTitle, year, quality);
    final store = DatabaseService.instance.store;
    final posterBox = store.box<PosterCacheEntry>();

    // Check ObjectBox cache first
    final query = posterBox
        .query(PosterCacheEntry_.cacheKey.equals(cacheKey))
        .build();
    final cachedEntries = query.find();
    query.close();

    PosterCacheEntry? cached = cachedEntries.isEmpty
        ? null
        : (cachedEntries..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)))
              .first;

    if (cachedEntries.length > 1) {
      final keepId = cached?.id;
      final duplicateIds = cachedEntries
          .where((entry) => keepId == null || entry.id != keepId)
          .map((entry) => entry.id)
          .toList();
      if (duplicateIds.isNotEmpty) {
        posterBox.removeMany(duplicateIds);
      }
    }

    if (cached != null &&
        cached.posterUrl != null &&
        cached.posterUrl!.isNotEmpty) {
      return cached.posterUrl;
    }

    // Try TMDb API first, with OMDb fallback
    final posterUrl = await TmdbService.fetchPosterUrl(
      movieTitle,
      year,
      imdbId: imdbId,
      imageSize: _tmdbSizeForQuality(quality),
    );

    // Upsert cache entry
    final entryToSave =
        cached ?? PosterCacheEntry(cacheKey: cacheKey, posterUrl: null);
    entryToSave.cacheKey = cacheKey;
    entryToSave.posterUrl = posterUrl;
    entryToSave.updatedAt = DateTime.now();
    posterBox.put(entryToSave);

    if (posterUrl != null) {
      return posterUrl;
    }

    // Fallback to local Oscar icon asset
    return 'assets/images/image_not_found.jpeg';
  }
}
