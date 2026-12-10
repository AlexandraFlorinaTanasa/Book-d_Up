import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/book.dart';
import '../models/experiment_models.dart';
import 'experimental_book_set_builder.dart';

class LocalBookService {
  LocalBookService._internal();
  static final LocalBookService _instance = LocalBookService._internal();
  factory LocalBookService() => _instance;

  static const String _catalogAssetPath = 'assets/books.json';
  static const String _keyParticipantId = 'pseudonym_participant_id';
  static const String _keyMatchedIds = 'saved_matched_book_ids';
  static const String _keyMatchHistoryIds = 'saved_match_history_ids';

  List<Book> _books = [];
  List<String> _matchHistoryIds = [];
  bool _isLoaded = false;

  Future<String> getCurrentParticipantId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyParticipantId) ?? 'neidentificat';
  }

  Future<List<Book>> loadBooks({bool forceReload = false}) async {
    if (_isLoaded && _books.isNotEmpty && !forceReload) {
      return List<Book>.unmodifiable(_books);
    }

    try {
      final String responseString = await rootBundle.loadString(_catalogAssetPath);
      final dynamic decoded = jsonDecode(responseString);

      final List<dynamic> rawList;
      if (decoded is List<dynamic>) {
        rawList = decoded;
      } else if (decoded is Map<String, dynamic> && decoded['books'] is List) {
        rawList = decoded['books'] as List<dynamic>;
      } else {
        throw const FormatException(
          'Structura JSON așteptată este o listă de cărți.',
        );
      }

      _books = rawList
          .where((item) => item is Map)
          .map(
            (item) => Book.fromJson(
          item is Map<String, dynamic>
              ? item
              : Map<String, dynamic>.from(item as Map),
        ),
      )
          .where((book) => book.stringId.isNotEmpty || book.title.isNotEmpty)
          .toList();

      final prefs = await SharedPreferences.getInstance();
      final List<String> matchedIds = prefs.getStringList(_keyMatchedIds) ?? [];
      final Set<String> matchedIdSet = matchedIds.toSet();

      for (final book in _books) {
        book.isMatched =
            book.stringId.isNotEmpty && matchedIdSet.contains(book.stringId);
      }

      _matchHistoryIds =
      List<String>.from(prefs.getStringList(_keyMatchHistoryIds) ?? []);
      if (_matchHistoryIds.isEmpty && matchedIds.isNotEmpty) {
        _matchHistoryIds = List<String>.from(matchedIds);
      }

      _isLoaded = true;
    } catch (e) {
      debugPrint('Eroare la încărcarea catalogului local: $e');
      rethrow;
    }

    return List<Book>.unmodifiable(_books);
  }

  List<Book> get books => List<Book>.unmodifiable(_books);

  List<Book> getAllBooks() => List<Book>.unmodifiable(_books);

  List<Book> getMatchedBooks() => _books.where((b) => b.isMatched).toList();

  /// Returnează istoricul match-urilor de la cel mai recent la cel mai vechi.
  List<Book> getMatchHistoryBooks() {
    final byId = {
      for (final book in _books)
        if (book.stringId.isNotEmpty) book.stringId: book,
    };

    final history = <Book>[];
    final seen = <String>{};
    for (final id in _matchHistoryIds.reversed) {
      if (seen.add(id)) {
        final book = byId[id];
        if (book != null) {
          history.add(book);
        }
      }
    }

    if (history.isEmpty) {
      return getMatchedBooks();
    }
    return List<Book>.unmodifiable(history);
  }

  Future<void> markAsSwiped(String stringId, bool isMatched) async {
    if (stringId.isEmpty) return;

    for (final book in _books) {
      if (book.stringId == stringId) {
        book.isMatched = isMatched;
        break;
      }
    }

    if (isMatched) {
      _matchHistoryIds.remove(stringId);
      _matchHistoryIds.add(stringId);
    }

    final prefs = await SharedPreferences.getInstance();
    final matchedIds = _books
        .where((b) => b.isMatched && b.stringId.isNotEmpty)
        .map((b) => b.stringId)
        .toSet()
        .toList();

    await prefs.setStringList(_keyMatchedIds, matchedIds);
    await prefs.setStringList(_keyMatchHistoryIds, _matchHistoryIds);
  }

  /// Returnează setul disjunct (Set A sau Set B) alocat interfeței curente
  /// pentru participantul activ, echilibrat ca genuri (implicit 25 cărți/set).
  Future<List<Book>> getExperimentalBooksForInterface({
    required ExperimentInterfaceType interfaceType,
    String? participantId,
    int perSetCount = ExperimentalBookSetBuilder.targetSetSize,
  }) async {
    if (!_isLoaded || _books.isEmpty) {
      await loadBooks();
    }

    final effectiveId = (participantId != null && participantId.trim().isNotEmpty)
        ? participantId.trim()
        : await getCurrentParticipantId();

    final sets = ExperimentalBookSetBuilder.buildBalancedSets(
      _books,
      perSetCount: perSetCount,
    );

    final assignedSetId = interfaceType == ExperimentInterfaceType.swipe
        ? ExperimentalBookSetBuilder.assignSetForSwipe(effectiveId)
        : ExperimentalBookSetBuilder.assignSetForList(effectiveId);

    final selectedBooks = assignedSetId == ExperimentBookSetId.setA
        ? sets.setA
        : sets.setB;

    // Resetăm starea locală de match pe setul proaspăt încărcat pentru condiția curentă
    for (final book in selectedBooks) {
      book.isMatched = false;
    }

    return List<Book>.unmodifiable(selectedBooks);
  }

  Future<List<Book>> getExperimentalBooks({int? limit}) async {
    if (!_isLoaded || _books.isEmpty) {
      await loadBooks();
    }
    if (limit != null && limit > 0 && _books.length > limit) {
      return List<Book>.unmodifiable(_books.take(limit));
    }
    return List<Book>.unmodifiable(_books);
  }

  Future<void> resetSessionMatches() async {
    for (final book in _books) {
      book.isMatched = false;
    }
    _matchHistoryIds.clear();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyMatchedIds);
    await prefs.remove(_keyMatchHistoryIds);
  }
}
