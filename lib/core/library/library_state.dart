import 'package:flutter/foundation.dart';

import 'favourite_train.dart';

@immutable
class LibraryState {
  const LibraryState({
    this.favourites = const <FavouriteTrain>[],
    this.recentSearches = const <String>[],
  });

  final List<FavouriteTrain> favourites;
  final List<String> recentSearches;

  /// How many searches are remembered before the oldest drops off.
  static const int maxRecentSearches = 20;

  bool isFavourite(String trainNumber) =>
      favourites.any((FavouriteTrain f) => f.number == trainNumber);

  LibraryState copyWith({
    List<FavouriteTrain>? favourites,
    List<String>? recentSearches,
  }) {
    return LibraryState(
      favourites: favourites ?? this.favourites,
      recentSearches: recentSearches ?? this.recentSearches,
    );
  }

  /// Most recent first, no duplicates, capped.
  LibraryState withRecent(String query) {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) {
      return this;
    }
    final List<String> next = <String>[
      trimmed,
      ...recentSearches.where(
        (String q) => q.toLowerCase() != trimmed.toLowerCase(),
      ),
    ];
    return copyWith(
      recentSearches: next.take(maxRecentSearches).toList(growable: false),
    );
  }

  LibraryState withFavouriteToggled(FavouriteTrain train) {
    final bool already = isFavourite(train.number);
    return copyWith(
      favourites: already
          ? favourites
              .where((FavouriteTrain f) => f.number != train.number)
              .toList(growable: false)
          : <FavouriteTrain>[train, ...favourites],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LibraryState &&
      listEquals(other.favourites, favourites) &&
      listEquals(other.recentSearches, recentSearches);

  @override
  int get hashCode => Object.hash(
        Object.hashAll(favourites),
        Object.hashAll(recentSearches),
      );
}
