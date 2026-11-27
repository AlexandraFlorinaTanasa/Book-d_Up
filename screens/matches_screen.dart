import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/book.dart';
import '../services/local_book_service.dart';
import 'book_detail_screen.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  final LocalBookService _bookService = LocalBookService();
  List<Book> _matchedBooks = [];
  int _totalBooksCount = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMatchesAndStats();
  }

  Future<void> _loadMatchesAndStats() async {
    if (_bookService.books.isEmpty) {
      await _bookService.loadBooks();
    }

    final allBooks = _bookService.getAllBooks();
    final matched = allBooks.where((b) => b.isMatched).toList();

    if (!mounted) return;
    setState(() {
      _matchedBooks = matched;
      _totalBooksCount = allBooks.length;
      _isLoading = false;
    });
  }

  String _getDominantGenre() {
    if (_matchedBooks.isEmpty) return 'Niciunul încă';

    final Map<String, int> genreCounts = {};
    for (final book in _matchedBooks) {
      for (final rawGenre in book.genres) {
        final genre = rawGenre.trim();
        if (genre.isEmpty) continue;
        genreCounts[genre] = (genreCounts[genre] ?? 0) + 1;
      }
    }

    if (genreCounts.isEmpty) return 'Diverse';

    final sortedGenres = genreCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sortedGenres.first.key;
  }

  Future<void> _openExternalLink(String? urlString) async {
    final trimmed = (urlString ?? '').trim();
    if (trimmed.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Link-ul extern nu este disponibil.')),
      );
      return;
    }

    final Uri? uri = Uri.tryParse(trimmed);
    final bool isValidWebUrl =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');

    if (!isValidWebUrl ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Nu s-a putut deschide link-ul: $trimmed')),
      );
    }
  }

  Widget _buildCoverThumbnail(Book book, ColorScheme colorScheme) {
    final cover = book.coverUrl?.trim() ?? '';
    if (cover.isEmpty) {
      return _buildFallbackIcon(colorScheme);
    }

    if (cover.startsWith('http://') || cover.startsWith('https://')) {
      return Image.network(
        cover,
        width: 50,
        height: 70,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildFallbackIcon(colorScheme),
      );
    }

    return Image.asset(
      cover,
      width: 50,
      height: 70,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _buildFallbackIcon(colorScheme),
    );
  }

  Widget _buildFallbackIcon(ColorScheme colorScheme) {
    return Container(
      width: 50,
      height: 70,
      color: colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(Icons.book, size: 28, color: colorScheme.onSurfaceVariant),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dominantGenre = _getDominantGenre();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lista ta de Match-uri'),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Container(
            margin: const EdgeInsets.all(16.0),
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    context,
                    icon: Icons.favorite,
                    label: 'Match-uri',
                    value: '${_matchedBooks.length} / $_totalBooksCount',
                    color: Colors.redAccent,
                  ),
                ),
                Container(
                  height: 40,
                  width: 1,
                  color: colorScheme.onSurface.withValues(alpha: 0.2),
                ),
                Expanded(
                  child: _buildStatItem(
                    context,
                    icon: Icons.auto_stories,
                    label: 'Genul dominant',
                    value: dominantGenre,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _matchedBooks.isEmpty
                ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.menu_book_outlined,
                      size: 56,
                      color: colorScheme.onSurface
                          .withValues(alpha: 0.4),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Nu ai încă titluri salvate în lista de match-uri.\nSelectează cărțile care te atrag pentru a le păstra aici.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colorScheme.onSurface
                            .withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            )
                : ListView.builder(
              itemCount: _matchedBooks.length,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemBuilder: (context, index) {
                final book = _matchedBooks[index];
                final trimmedAuthor = book.author.trim();

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  color: colorScheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BookDetailScreen(
                            book: book,
                            onOpenExternalUrl: _openExternalLink,
                          ),
                        ),
                      );
                      await _loadMatchesAndStats();
                    },
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _buildCoverThumbnail(book, colorScheme),
                    ),
                    title: Text(
                      book.title,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    subtitle: trimmedAuthor.isNotEmpty
                        ? Text(
                      'de $trimmedAuthor',
                      style: TextStyle(
                        color: colorScheme.onSurface
                            .withValues(alpha: 0.7),
                      ),
                    )
                        : null,
                    trailing: IconButton(
                      icon: Icon(
                        Icons.open_in_new,
                        color: colorScheme.primary,
                      ),
                      tooltip: 'Deschide pagina cărții',
                      onPressed: () => _openExternalLink(book.url),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
      BuildContext context, {
        required IconData icon,
        required String label,
        required String value,
        required Color color,
      }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface,
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            color: colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }
}