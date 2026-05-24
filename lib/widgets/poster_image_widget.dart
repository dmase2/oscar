import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/oscar_winner.dart';
import '../services/poster_service.dart';

class PosterImageWidget extends StatefulWidget {
  final OscarWinner oscar;
  final PosterQuality quality;

  const PosterImageWidget({
    super.key,
    required this.oscar,
    this.quality = PosterQuality.thumbnail,
  });

  @override
  State<PosterImageWidget> createState() => _PosterImageWidgetState();
}

class _PosterImageWidgetState extends State<PosterImageWidget> {
  static final Map<String, String?> _posterCache = {};
  static final Map<String, Future<String?>> _inFlightPosterFetches = {};
  static const _maxCacheSize = 300;
  String? _posterUrl;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _posterUrl = null;
    _fetchPoster();
  }

  @override
  void didUpdateWidget(covariant PosterImageWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.oscar != widget.oscar ||
        oldWidget.quality != widget.quality) {
      _posterUrl = null;
      _fetchPoster();
    }
  }

  Future<void> _fetchPoster() async {
    final cacheKey =
        '${widget.oscar.film}_${widget.oscar.yearFilm}_${widget.quality.name}';
    if (_posterCache.containsKey(cacheKey)) {
      setState(() {
        _posterUrl = _posterCache[cacheKey];
        _loading = false;
      });
      return;
    }
    setState(() => _loading = true);
    final film = widget.oscar.film;
    final year = widget.oscar.yearFilm;
    final imdbId = widget.oscar.filmId;

    final posterFuture = _inFlightPosterFetches.putIfAbsent(
      cacheKey,
      () => PosterService.getPosterUrl(
        film,
        year,
        imdbId,
        quality: widget.quality,
      ),
    );

    String? posterUrl;
    try {
      posterUrl = await posterFuture;
    } finally {
      _inFlightPosterFetches.remove(cacheKey);
    }

    if (_posterCache.length >= _maxCacheSize) {
      _posterCache.remove(_posterCache.keys.first);
    }
    _posterCache[cacheKey] = posterUrl;
    if (mounted) {
      setState(() {
        _posterUrl = posterUrl;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    Widget noPosterWidget(String assetPath) {
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Tooltip(
          message: 'Click for Details',
          child: Center(child: Image.asset(assetPath, fit: BoxFit.contain)),
        ),
      );
    }

    // Show honorary_oscar.png for special awards
    if (widget.oscar.className?.toLowerCase() == 'special') {
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Tooltip(
          message: 'Click for Details',
          child: Image.asset(
            'assets/images/honorary_oscar.png',
            fit: BoxFit.contain,
          ),
        ),
      );
    }

    if (_posterUrl != null) {
      if (_posterUrl!.startsWith('assets/')) {
        return noPosterWidget(_posterUrl!);
      } else {
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Tooltip(
            message: 'Click for Details',
            child: CachedNetworkImage(
              imageUrl: _posterUrl!,
              fit: BoxFit.cover,
              placeholder: (context, url) =>
                  const Center(child: CircularProgressIndicator()),
              errorWidget: (context, url, error) =>
                  noPosterWidget('assets/images/image_not_found.jpeg'),
            ),
          ),
        );
      }
    }
    return noPosterWidget('assets/images/image_not_found.jpeg');
  }
}
