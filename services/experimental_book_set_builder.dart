import '../models/book.dart';

enum ExperimentBookSetId { setA, setB }

class BalancedBookSets {
  final List<Book> setA;
  final List<Book> setB;

  const BalancedBookSets({
    required this.setA,
    required this.setB,
  });
}

class ExperimentalBookSetBuilder {
  static const int targetSetSize = 25; // Între 20 și 30 de cărți per set

  static String _bookKey(Book book) {
    if (book.stringId.trim().isNotEmpty) return book.stringId.trim();
    return '${book.title.trim()}|${book.author.trim()}|${identityHashCode(book)}';
  }

  /// Construiește două seturi disjuncte (Set A și Set B) de câte [perSetCount] cărți,
  /// echilibrate pe genuri în mod determinist (fără aleatorism necontrolat).
  static BalancedBookSets buildBalancedSets(
      List<Book> allBooks, {
        int perSetCount = targetSetSize,
      }) {
    final validBooks =
    allBooks.where((b) => b.title.trim().isNotEmpty).toList();

    // Grupăm cărțile după primul gen (normalizat) pentru echilibrare
    final Map<String, List<Book>> byPrimaryGenre = {};
    for (final book in validBooks) {
      final rawGenre =
      book.genres.isNotEmpty ? book.genres.first.trim().toLowerCase() : '';
      final primaryGenre = rawGenre.isEmpty ? 'general' : rawGenre;
      byPrimaryGenre.putIfAbsent(primaryGenre, () => []).add(book);
    }

    // Sortăm cheile de gen pentru determinism absolut
    final sortedGenres = byPrimaryGenre.keys.toList()..sort();

    final List<Book> orderedBalancedPool = [];
    final Map<String, int> genreCursors = {
      for (final g in sortedGenres) g: 0,
    };

    final maxNeeded = perSetCount * 2;
    bool addedInRound = true;

    while (orderedBalancedPool.length < maxNeeded && addedInRound) {
      addedInRound = false;
      for (final genre in sortedGenres) {
        if (orderedBalancedPool.length >= maxNeeded) break;
        final bucket = byPrimaryGenre[genre]!;
        final cursor = genreCursors[genre]!;
        if (cursor < bucket.length) {
          orderedBalancedPool.add(bucket[cursor]);
          genreCursors[genre] = cursor + 1;
          addedInRound = true;
        }
      }
    }

    // Dacă nu s-au atins [maxNeeded] din bucket-uri, completăm cu restul cărților neincluse
    if (orderedBalancedPool.length < maxNeeded) {
      final usedKeys = orderedBalancedPool.map(_bookKey).toSet();
      for (final book in validBooks) {
        if (orderedBalancedPool.length >= maxNeeded) break;
        final key = _bookKey(book);
        if (!usedKeys.contains(key)) {
          orderedBalancedPool.add(book);
          usedKeys.add(key);
        }
      }
    }

    // Repartizăm alternativ în Set A și Set B pentru echivalență de genuri
    final List<Book> setA = [];
    final List<Book> setB = [];

    for (var i = 0; i < orderedBalancedPool.length; i++) {
      if (i.isEven && setA.length < perSetCount) {
        setA.add(orderedBalancedPool[i]);
      } else if (setB.length < perSetCount) {
        setB.add(orderedBalancedPool[i]);
      } else if (setA.length < perSetCount) {
        setA.add(orderedBalancedPool[i]);
      }
    }

    return BalancedBookSets(setA: setA, setB: setB);
  }
}
