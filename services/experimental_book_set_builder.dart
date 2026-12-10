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

  /// Construiește două seturi disjuncte (Set A și Set B) de câte [targetSetSize] cărți,
  /// echilibrate pe genuri în mod determinist (fără aleatorism necontrolat).
  static BalancedBookSets buildBalancedSets(
      List<Book> allBooks, {
        int perSetCount = targetSetSize,
      }) {
    final validBooks = allBooks
        .where((b) => b.title.trim().isNotEmpty)
        .toList();

    // Grupăm cărțile după primul gen (normalizat) pentru echilibrare
    final Map<String, List<Book>> byPrimaryGenre = {};
    for (final book in validBooks) {
      final primaryGenre = book.genres.isNotEmpty
          ? book.genres.first.trim().toLowerCase()
          : 'general';
      byPrimaryGenre.putIfAbsent(primaryGenre.isEmpty ? 'general' : primaryGenre, () => []);
      byPrimaryGenre[primaryGenre.isEmpty ? 'general' : primaryGenre]!.add(book);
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
      final usedIds = orderedBalancedPool.map((b) => b.stringId).toSet();
      for (final book in validBooks) {
        if (orderedBalancedPool.length >= maxNeeded) break;
        if (!usedIds.contains(book.stringId)) {
          orderedBalancedPool.add(book);
          usedIds.add(book.stringId);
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

  /// Alternează determinist care set merge la Swipe și care merge la Listă,
  /// pe baza identificatorului pseudoanonimizat al participantului (ex. pt_mssgvf_6b77h).
  static ExperimentBookSetId assignSetForSwipe(String participantId) {
    final cleanId = participantId.trim();
    if (cleanId.isEmpty) return ExperimentBookSetId.setA;

    int sum = 0;
    for (final codeUnit in cleanId.codeUnits) {
      sum += codeUnit;
    }
    return sum.isEven ? ExperimentBookSetId.setA : ExperimentBookSetId.setB;
  }

  static ExperimentBookSetId assignSetForList(String participantId) {
    return assignSetForSwipe(participantId) == ExperimentBookSetId.setA
        ? ExperimentBookSetId.setB
        : ExperimentBookSetId.setA;
  }
}