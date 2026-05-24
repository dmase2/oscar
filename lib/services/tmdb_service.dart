import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'omdb_service.dart';

enum TmdbPosterSize { thumbnail, detail }

class TmdbService {
  static Future<int?> fetchTotalBoxOffice(String title, int year) async {
    final queryParameters = {
      'api_key': _apiKey,
      'query': title,
      'year': year.toString(),
    };
    final uri = Uri.parse(_baseUrl).replace(queryParameters: queryParameters);
    final response = await http.get(uri);
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['results'] != null && data['results'].isNotEmpty) {
        final movieId = data['results'][0]['id'];
        final detailsUrl =
            'https://api.themoviedb.org/3/movie/$movieId?api_key=$_apiKey';
        final detailsResponse = await http.get(Uri.parse(detailsUrl));
        if (detailsResponse.statusCode == 200) {
          final detailsData = json.decode(detailsResponse.body);
          if (detailsData['revenue'] != null) {
            return detailsData['revenue'] as int;
          }
        }
      }
    }
    return null;
  }

  static const String _apiKey =
      '4572c6689ec8341e580bdd81a126d08d'; // Replace with your TMDb API key
  static const String _baseUrl = 'https://api.themoviedb.org/3/search/movie';

  static String _imageBaseUrl(TmdbPosterSize size) {
    switch (size) {
      case TmdbPosterSize.detail:
        return 'https://image.tmdb.org/t/p/w780';
      case TmdbPosterSize.thumbnail:
        return 'https://image.tmdb.org/t/p/w342';
    }
  }

  static Future<String?> fetchPosterUrl(
    String title,
    int year, {
    String? imdbId,
    TmdbPosterSize imageSize = TmdbPosterSize.thumbnail,
  }) async {
    final queryParameters = {
      'api_key': _apiKey,
      'query': title,
      'year': year.toString(),
    };
    final uri = Uri.parse(_baseUrl).replace(queryParameters: queryParameters);
    try {
      final response = await http.get(uri);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null && data['results'].isNotEmpty) {
          // Try to find an exact match for title and year
          final results = data['results'] as List;
          final normalizedTitle = title.trim().toLowerCase();
          final exactMatch = results.firstWhere((movie) {
            final movieTitle = (movie['title'] ?? '')
                .toString()
                .trim()
                .toLowerCase();
            final releaseDate = (movie['release_date'] ?? '').toString();
            final movieYear = releaseDate.isNotEmpty
                ? int.tryParse(releaseDate.substring(0, 4))
                : null;
            return movieTitle == normalizedTitle && movieYear == year;
          }, orElse: () => null);
          final movie = exactMatch ?? results[0];
          final posterPath = movie['poster_path'];
          if (posterPath != null) {
            final posterUrl = '${_imageBaseUrl(imageSize)}$posterPath';
            return posterUrl;
          }

          if (kDebugMode) {
            debugPrint(
              'TMDb missing poster path for "$title" ($year), matched="${movie['title']}" (${movie['release_date']}).',
            );
          }
        } else if (kDebugMode) {
          debugPrint('TMDb had no results for "$title" ($year).');
        }
      } else if (kDebugMode) {
        debugPrint(
          'TMDb request failed for "$title" ($year) with HTTP ${response.statusCode}.',
        );
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('TMDb HTTP exception for "$title" ($year): $e\n$st');
      }
    }

    // Try OMDb as fallback
    if (imdbId != null && imdbId.isNotEmpty) {
      try {
        final omdbPoster = await OmdbService.fetchPosterUrl(imdbId);
        if (omdbPoster != null) {
          return omdbPoster;
        }
      } catch (e, st) {
        if (kDebugMode) {
          debugPrint('OMDb fallback exception for imdbId=$imdbId: $e\n$st');
        }
      }
    }

    return null;
  }
}
