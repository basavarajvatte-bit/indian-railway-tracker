import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/library/favourite_train.dart';
import '../core/library/library_state.dart';

/// Saves favourites and recent searches on the device.
///
/// Both are things the user typed or tapped, kept locally, never sent anywhere.
class LibraryStore {
  const LibraryStore();

  static const String _favouritesKey = 'library.favourites';
  static const String _recentKey = 'library.recentSearches';

  Future<LibraryState> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<String> recent = prefs.getStringList(_recentKey) ?? <String>[];
      return LibraryState(
        favourites: _readFavourites(prefs.getString(_favouritesKey)),
        recentSearches: recent.take(LibraryState.maxRecentSearches).toList(),
      );
    } on Exception {
      // A corrupt entry must not stop the app from starting.
      return const LibraryState();
    }
  }

  /// One bad stored value must not cost the user their other lists, so this
  /// fails on its own and returns an empty list.
  static List<FavouriteTrain> _readFavourites(String? raw) {
    if (raw == null || raw.isEmpty) {
      return const <FavouriteTrain>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        return const <FavouriteTrain>[];
      }
      return decoded
          .map(FavouriteTrain.fromJson)
          .whereType<FavouriteTrain>()
          .toList(growable: false);
    } on FormatException {
      return const <FavouriteTrain>[];
    }
  }

  Future<void> save(LibraryState state) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _favouritesKey,
        jsonEncode(
          state.favourites.map((FavouriteTrain f) => f.toJson()).toList(),
        ),
      );
      await prefs.setStringList(_recentKey, state.recentSearches);
    } on Exception {
      // Saving is a convenience; failing it must not break the screen.
    }
  }
}
