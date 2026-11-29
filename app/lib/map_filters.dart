import 'package:latlong2/latlong.dart';

import 'models.dart';

enum SightingWindow { all, day, week }

/// Filters the loaded snapshot, not an exhaustive search of all community data.
class MapFilters {
  const MapFilters({
    this.query = '',
    this.window = SightingWindow.all,
    this.favoritesOnly = false,
    this.radiusKm,
    this.center,
  });

  final String query;
  final SightingWindow window;
  final bool favoritesOnly;
  final double? radiusKm;
  final LatLng? center;

  bool get isActive =>
      query.trim().isNotEmpty ||
      window != SightingWindow.all ||
      favoritesOnly ||
      radiusKm != null;

  MapFilters copyWith({
    String? query,
    SightingWindow? window,
    bool? favoritesOnly,
  }) => MapFilters(
    query: query ?? this.query,
    window: window ?? this.window,
    favoritesOnly: favoritesOnly ?? this.favoritesOnly,
    radiusKm: radiusKm,
    center: center,
  );

  static Sighting? latestSighting(Cat cat) {
    if (cat.sightings.isEmpty) return null;
    return cat.sightings.reduce((a, b) => a.seenAt.isAfter(b.seenAt) ? a : b);
  }

  List<Cat> apply(
    Iterable<Cat> cats, {
    required DateTime now,
    Set<String> favoriteIds = const {},
  }) {
    final needle = query.trim().toLowerCase();
    final cutoff = switch (window) {
      SightingWindow.all => null,
      SightingWindow.day => now.subtract(const Duration(hours: 24)),
      SightingWindow.week => now.subtract(const Duration(days: 7)),
    };
    const distance = Distance(roundResult: false);
    return cats.where((cat) {
      final latest = latestSighting(cat);
      if (latest == null) return false;
      if (needle.isNotEmpty &&
          !cat.name.toLowerCase().contains(needle) &&
          !cat.description.toLowerCase().contains(needle)) {
        return false;
      }
      if (favoritesOnly && !favoriteIds.contains(cat.id)) return false;
      if (cutoff != null &&
          (latest.seenAt.isBefore(cutoff) || latest.seenAt.isAfter(now))) {
        return false;
      }
      if (radiusKm != null) {
        if (center == null || radiusKm! <= 0) return false;
        // Distance's default rounding must not silently include outside points.
        final meters = distance.distance(
          center!,
          LatLng(latest.latitude, latest.longitude),
        );
        if (meters > radiusKm! * 1000 + 0.000001) return false;
      }
      return true;
    }).toList();
  }
}
