import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/book.dart';

class LocalBookCatalogService {
  static const String _assetPath = 'assets/books.json';

  List<Book>? _cachedBooks;

  Future<List<Book>> loadBooksFromLocalJson({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedBooks != null) {
      return List<Book>.unmodifiable(_cachedBooks!);
    }

    try {
      final String responseString = await rootBundle.loadString(_assetPath);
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

      final parsedBooks = rawList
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

      _cachedBooks = parsedBooks;
      return List<Book>.unmodifiable(_cachedBooks!);
    } catch (e, stackTrace) {
      debugPrint('Eroare la încărcarea catalogului local ($_assetPath): $e');
      debugPrintStack(stackTrace: stackTrace);
      throw Exception('Nu s-a putut încărca catalogul local de cărți.');
    }
  }

  void clearCache() {
    _cachedBooks = null;
  }
}