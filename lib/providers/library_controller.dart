import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/library/favourite_train.dart';
import '../core/library/library_state.dart';
import '../services/library_store.dart';

class LibraryController extends StateNotifier<LibraryState> {
  LibraryController(this._store, LibraryState initial) : super(initial);

  final LibraryStore _store;

  Future<void> recordSearch(String query) async {
    final LibraryState next = state.withRecent(query);
    if (next == state) {
      return;
    }
    state = next;
    await _store.save(state);
  }

  Future<void> toggleFavourite(FavouriteTrain train) async {
    state = state.withFavouriteToggled(train);
    await _store.save(state);
  }

  Future<void> clearRecentSearches() async {
    state = state.copyWith(recentSearches: const <String>[]);
    await _store.save(state);
  }
}

final Provider<LibraryStore> libraryStoreProvider = Provider<LibraryStore>(
  (Ref ref) => const LibraryStore(),
);

final StateNotifierProvider<LibraryController, LibraryState>
libraryControllerProvider =
    StateNotifierProvider<LibraryController, LibraryState>((Ref ref) {
      return LibraryController(
        ref.watch(libraryStoreProvider),
        const LibraryState(),
      );
    });
