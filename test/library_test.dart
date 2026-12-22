import 'package:flutter_test/flutter_test.dart';
import 'package:railpath/core/library/favourite_train.dart';
import 'package:railpath/core/library/library_state.dart';
import 'package:railpath/services/library_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LibraryState', () {
    test(
      'a new search goes to the front and duplicates move, not multiply',
      () {
        const LibraryState empty = LibraryState();
        final LibraryState one = empty.withRecent('12951');
        final LibraryState two = one.withRecent('shatabdi');
        final LibraryState again = two.withRecent('12951');

        expect(two.recentSearches, <String>['shatabdi', '12951']);
        expect(again.recentSearches, <String>['12951', 'shatabdi']);
      },
    );

    test('matching ignores case, so "Shatabdi" does not sit twice', () {
      final LibraryState state = const LibraryState()
          .withRecent('Shatabdi')
          .withRecent('shatabdi');
      expect(state.recentSearches, hasLength(1));
    });

    test('an empty or whitespace query is not recorded', () {
      const LibraryState state = LibraryState();
      expect(state.withRecent('').recentSearches, isEmpty);
      expect(state.withRecent('   ').recentSearches, isEmpty);
    });

    test('the list is capped and the oldest drops off', () {
      LibraryState state = const LibraryState();
      for (int i = 0; i < 30; i++) {
        state = state.withRecent('q$i');
      }
      expect(state.recentSearches, hasLength(LibraryState.maxRecentSearches));
      expect(state.recentSearches.first, 'q29');
      expect(state.recentSearches, isNot(contains('q0')));
    });

    test('toggling a favourite adds it, then removes it', () {
      const FavouriteTrain train = FavouriteTrain(
        number: '12951',
        name: 'Mumbai Rajdhani Express',
      );
      const LibraryState empty = LibraryState();

      final LibraryState added = empty.withFavouriteToggled(train);
      expect(added.isFavourite('12951'), isTrue);
      expect(added.favourites, hasLength(1));

      final LibraryState removed = added.withFavouriteToggled(train);
      expect(removed.isFavourite('12951'), isFalse);
      expect(removed.favourites, isEmpty);
    });
  });

  group('LibraryStore', () {
    test('saves and restores favourites and recent searches', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const LibraryStore store = LibraryStore();

      final LibraryState state = const LibraryState()
          .withRecent('12951')
          .withFavouriteToggled(
            const FavouriteTrain(number: '12009', name: 'Shatabdi Express'),
          );
      await store.save(state);
      final LibraryState restored = await store.load();

      expect(restored.recentSearches, <String>['12951']);
      expect(restored.favourites.single.number, '12009');
      expect(restored.favourites.single.name, 'Shatabdi Express');
    });

    test('a corrupt favourites entry is ignored, not fatal', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'library.favourites': 'not json at all',
        'library.recentSearches': <String>['12951'],
      });
      const LibraryStore store = LibraryStore();

      final LibraryState restored = await store.load();

      expect(restored.favourites, isEmpty);
      expect(restored.recentSearches, <String>['12951']);
    });

    test('a malformed favourite object is dropped, the good one is kept', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'library.favourites':
            '[{"number":"12951","name":"Rajdhani"},{"number":""},{"name":"x"}]',
      });
      const LibraryStore store = LibraryStore();

      final LibraryState restored = await store.load();

      expect(restored.favourites, hasLength(1));
      expect(restored.favourites.single.number, '12951');
    });
  });
}
