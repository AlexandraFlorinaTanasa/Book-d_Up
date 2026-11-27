import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/book.dart';
import '../services/local_book_service.dart';
import 'matches_screen.dart';

class SwipeDecisionLog {
  final String bookId;
  final String bookTitle;
  final bool isMatch;
  final int decisionTimeMs;
  final DateTime timestamp;

  SwipeDecisionLog({
    required this.bookId,
    required this.bookTitle,
    required this.isMatch,
    required this.decisionTimeMs,
    required this.timestamp,
  });
}

class SwipeHomeScreen extends StatefulWidget {
  final VoidCallback? onPhaseCompleted;

  const SwipeHomeScreen({super.key, this.onPhaseCompleted});

  @override
  State<SwipeHomeScreen> createState() => _SwipeHomeScreenState();
}

class _SwipeHomeScreenState extends State<SwipeHomeScreen> {
  final CardSwiperController _controller = CardSwiperController();
  final LocalBookService _bookService = LocalBookService();
  final Stopwatch _cardStopwatch = Stopwatch();
  final List<SwipeDecisionLog> _decisionLogs = [];

  List<Book> _books = [];
  bool _isLoading = true;
  bool _isExporting = false;
  String? _errorMessage;
  bool _isOffline = false;
  bool _deckFinished = false;

  @override
  void initState() {
    super.initState();
    _checkConnectivityAndLoadData();
  }

  @override
  void dispose() {
    _cardStopwatch.stop();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _checkConnectivityAndLoadData() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      final allBooks = await _bookService.loadBooks();

      if (!mounted) return;
      setState(() {
        _isOffline = connectivityResult.contains(ConnectivityResult.none);
        _books = allBooks;
        _isLoading = false;
        _deckFinished = allBooks.isEmpty;
      });

      if (_books.isNotEmpty) {
        _cardStopwatch
          ..reset()
          ..start();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Eroare la încărcarea datelor: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _exportStudyData() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final participantId =
          prefs.getString('pseudonym_participant_id') ??
              prefs.getString('participant_id') ??
              'necunoscut';
      final startMode =
          prefs.getString('experiment_start_mode') ?? 'nespecificat';

      final StringBuffer csvContent = StringBuffer();
      csvContent.writeln(
        'ParticipantID,StartMode,InterfaceMode,BookID,BookTitle,IsMatch,DecisionTimeMs,Timestamp',
      );

      for (final log in _decisionLogs) {
        final safeTitle = '"${log.bookTitle.replaceAll('"', '""')}"';
        csvContent.writeln(
          '$participantId,$startMode,swipe,${log.bookId},$safeTitle,${log.isMatch ? 1 : 0},${log.decisionTimeMs},${log.timestamp.toIso8601String()}',
        );
      }

      final directory = await getTemporaryDirectory();
      final path =
          '${directory.path}/swipe_experiment_${participantId}_${DateTime.now().millisecondsSinceEpoch}.csv';
      final File file = File(path);

      await file.writeAsString(csvContent.toString());

      await Share.shareXFiles(
        [XFile(path)],
        text: 'Date sesiune Swipe - Participant: $participantId',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Eroare la export: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  void _showExportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Panou Experimentator'),
        content: Text(
          'Dorești să exporți cele ${_decisionLogs.length} decizii înregistrate în această sesiune?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Anulează'),
          ),
          ElevatedButton(
            onPressed: _isExporting
                ? null
                : () {
              Navigator.pop(dialogContext);
              _exportStudyData();
            },
            child: const Text('Exportă (CSV)'),
          ),
        ],
      ),
    );
  }

  void _finishDeckIfNeeded() {
    _cardStopwatch.stop();
    if (!_deckFinished && mounted) {
      setState(() => _deckFinished = true);
    }
  }

  Widget _buildHeaderLogo(ColorScheme colorScheme) {
    return GestureDetector(
      onLongPress: () => _showExportDialog(context),
      child: Image.asset(
        'assets/images/logo.png',
        height: 40,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const Text(
          'Book\'d Up',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeaderLogo(colorScheme),
            const SizedBox(width: 10),
            const Text(
              'Book\'d Up',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          if (_isOffline)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Center(
                child: Chip(
                  avatar: const Icon(
                    Icons.cloud_off,
                    size: 16,
                    color: Colors.orange,
                  ),
                  label: const Text(
                    'Mod Offline',
                    style: TextStyle(fontSize: 12),
                  ),
                  backgroundColor: colorScheme.surfaceContainerHighest,
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.favorite, color: Colors.red),
            tooltip: 'Lista de match-uri',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MatchesScreen()),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.red,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _checkConnectivityAndLoadData,
                icon: const Icon(Icons.refresh),
                label: const Text('Reîncearcă'),
              ),
            ],
          ),
        ),
      )
          : (_books.isEmpty || _deckFinished)
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.done_all_rounded,
                size: 70,
                color: colorScheme.primary.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 16),
              Text(
                'Etapa Single Card finalizată!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Ai parcurs cărțile disponibile în acest set.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: colorScheme.onSurface
                      .withValues(alpha: 0.7),
                ),
              ),
              if (widget.onPhaseCompleted != null) ...[
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: widget.onPhaseCompleted,
                  child: const Text('Continuă la evaluare'),
                ),
              ],
            ],
          ),
        ),
      )
          : SafeArea(
        child: Column(
          children: [
            Expanded(
              child: CardSwiper(
                controller: _controller,
                cardsCount: _books.length,
                isLoop: false,
                allowedSwipeDirection:
                const AllowedSwipeDirection.symmetric(
                  horizontal: true,
                ),
                cardBuilder:
                    (context, index, percentX, percentY) {
                  return BookCardItem(book: _books[index]);
                },
                onEnd: _finishDeckIfNeeded,
                onSwipe: (previousIndex, currentIndex, direction) {
                  if (previousIndex < 0 ||
                      previousIndex >= _books.length) {
                    return true;
                  }

                  _cardStopwatch.stop();
                  final elapsedMs =
                      _cardStopwatch.elapsedMilliseconds;

                  final currentBook = _books[previousIndex];
                  final bool isMatch =
                      direction == CardSwiperDirection.right;

                  _bookService.markAsSwiped(
                    currentBook.stringId,
                    isMatch,
                  );
                  _decisionLogs.add(
                    SwipeDecisionLog(
                      bookId: currentBook.stringId,
                      bookTitle: currentBook.title,
                      isMatch: isMatch,
                      decisionTimeMs: elapsedMs,
                      timestamp: DateTime.now(),
                    ),
                  );

                  if (currentIndex == null ||
                      currentIndex >= _books.length) {
                    _finishDeckIfNeeded();
                  } else {
                    _cardStopwatch
                      ..reset()
                      ..start();
                  }
                  return true;
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  FloatingActionButton(
                    heroTag: 'leftBtn',
                    backgroundColor: colorScheme.surface,
                    onPressed: () => _controller
                        .swipe(CardSwiperDirection.left),
                    child: const Icon(
                      Icons.close,
                      color: Colors.red,
                      size: 30,
                    ),
                  ),
                  FloatingActionButton(
                    heroTag: 'rightBtn',
                    backgroundColor: colorScheme.surface,
                    onPressed: () => _controller
                        .swipe(CardSwiperDirection.right),
                    child: const Icon(
                      Icons.favorite,
                      color: Colors.red,
                      size: 30,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BookCardItem extends StatelessWidget {
  final Book book;

  const BookCardItem({super.key, required this.book});

  Widget _buildCoverImage(
      String rawPath, {
        required BoxFit fit,
        double? height,
        Widget? fallback,
      }) {
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty) {
      return fallback ?? const Icon(Icons.menu_book_rounded, size: 45);
    }

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Image.network(
        trimmed,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) =>
        fallback ?? const Icon(Icons.broken_image, size: 45),
      );
    }

    return Image.asset(
      trimmed,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) =>
      fallback ?? const Icon(Icons.menu_book_rounded, size: 45),
    );
  }

  void _showZoomedCover(BuildContext context, String imagePath) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              Container(color: Colors.black.withValues(alpha: 0.9)),
              Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: _buildCoverImage(
                    imagePath,
                    fit: BoxFit.contain,
                    fallback: const Icon(
                      Icons.broken_image,
                      color: Colors.white,
                      size: 60,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 40,
                right: 20,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 30),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showFullDetailsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final colorScheme = theme.colorScheme;

        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius:
                const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.all(20.0),
              child: ListView(
                controller: scrollController,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colorScheme.onSurface.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (book.coverUrl != null &&
                      book.coverUrl!.trim().isNotEmpty)
                    Center(
                      child: GestureDetector(
                        onTap: () => _showZoomedCover(context, book.coverUrl!),
                        child: InteractiveViewer(
                          minScale: 0.5,
                          maxScale: 4.0,
                          child: _buildCoverImage(
                            book.coverUrl!,
                            height: 200,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    book.title,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'de ${book.author}',
                    style: TextStyle(
                      fontSize: 14,
                      color: colorScheme.primary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    book.bio ?? book.description ?? 'Fără descriere disponibilă.',
                    style: TextStyle(
                      fontSize: 14,
                      color: colorScheme.onSurface.withValues(alpha: 0.9),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (book.genres.isNotEmpty) ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: book.genres
                          .map(
                            (genre) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            genre,
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      )
                          .toList(),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (book.vibe != null)
                          _buildDetailRow(
                              context, Icons.bolt, 'Vibe:', book.vibe!),
                        if (book.relationshipType != null) ...[
                          const SizedBox(height: 6),
                          _buildDetailRow(
                            context,
                            Icons.handshake_outlined,
                            'Relație:',
                            book.relationshipType!,
                          ),
                        ],
                        if (book.loveLanguage != null) ...[
                          const SizedBox(height: 6),
                          _buildDetailRow(
                            context,
                            Icons.favorite_border,
                            'Limbajul iubirii:',
                            book.loveLanguage!,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (book.greenFlags.isNotEmpty) ...[
                    const Text(
                      '🟢 Green Flags:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...book.greenFlags.map(
                          (flag) => Padding(
                        padding: const EdgeInsets.only(bottom: 3, left: 8),
                        child: Text(
                          '• $flag',
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (book.redFlags.isNotEmpty) ...[
                    const Text(
                      '🔴 Red Flags:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.redAccent,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...book.redFlags.map(
                          (flag) => Padding(
                        padding: const EdgeInsets.only(bottom: 3, left: 8),
                        child: Text(
                          '• $flag',
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (book.icebreaker != null &&
                      book.icebreaker!.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: colorScheme.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.lightbulb_outline,
                            color: Colors.amber,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Icebreaker: ${book.icebreaker}',
                              style: TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      key: ValueKey(book.stringId),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24.0),
        color: colorScheme.surface,
        border: Border.all(
          color: colorScheme.outline.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.hardEdge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 140,
            padding: const EdgeInsets.only(top: 10),
            child: Stack(
              alignment: Alignment.center,
              children: [
                GestureDetector(
                  onTap: () {
                    if (book.coverUrl != null &&
                        book.coverUrl!.trim().isNotEmpty) {
                      _showZoomedCover(context, book.coverUrl!);
                    }
                  },
                  child: _buildCoverImage(
                    book.coverUrl ?? '',
                    fit: BoxFit.contain,
                    fallback: Icon(
                      Icons.menu_book_rounded,
                      size: 45,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
                if (book.rating != null)
                  Positioned(
                    top: 4,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surface.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star,
                            color: Colors.amber,
                            size: 13,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${book.rating}',
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  top: 4,
                  left: 12,
                  child: InkWell(
                    onTap: () => _showFullDetailsSheet(context),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: colorScheme.surface.withValues(alpha: 0.85),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.fullscreen,
                        size: 18,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1),
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey('${book.stringId}_scroll'),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          book.title,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.open_in_full,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        tooltip: 'Vezi ecran complet',
                        onPressed: () => _showFullDetailsSheet(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'de ${book.author}',
                    style: TextStyle(
                      fontSize: 13,
                      color: colorScheme.onSurface.withValues(alpha: 0.7),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  if (book.genres.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: book.genres
                          .map(
                            (genre) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            genre,
                            style: TextStyle(
                              fontSize: 10,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (book.tagline != null && book.tagline!.isNotEmpty) ...[
                    Text(
                      '"${book.tagline}"',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.primary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    book.bio ?? book.description ?? 'Fără descriere disponibilă.',
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurface.withValues(alpha: 0.9),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (book.vibe != null)
                          _buildDetailRow(
                              context, Icons.bolt, 'Vibe:', book.vibe!),
                        if (book.relationshipType != null) ...[
                          const SizedBox(height: 4),
                          _buildDetailRow(
                            context,
                            Icons.handshake_outlined,
                            'Relație:',
                            book.relationshipType!,
                          ),
                        ],
                        if (book.loveLanguage != null) ...[
                          const SizedBox(height: 4),
                          _buildDetailRow(
                            context,
                            Icons.favorite_border,
                            'Limbajul iubirii:',
                            book.loveLanguage!,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (book.greenFlags.isNotEmpty) ...[
                    const Text(
                      '🟢 Green Flags:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    ...book.greenFlags.map(
                          (flag) => Padding(
                        padding: const EdgeInsets.only(bottom: 2, left: 6),
                        child: Text(
                          '• $flag',
                          style: TextStyle(
                            fontSize: 11,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (book.redFlags.isNotEmpty) ...[
                    const Text(
                      '🔴 Red Flags:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.redAccent,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    ...book.redFlags.map(
                          (flag) => Padding(
                        padding: const EdgeInsets.only(bottom: 2, left: 6),
                        child: Text(
                          '• $flag',
                          style: TextStyle(
                            fontSize: 11,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (book.icebreaker != null &&
                      book.icebreaker!.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: colorScheme.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.lightbulb_outline,
                            color: Colors.amber,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Icebreaker: ${book.icebreaker}',
                              style: TextStyle(
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(
      BuildContext context,
      IconData icon,
      String title,
      String value,
      ) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 13, color: colorScheme.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '$title $value',
            style: TextStyle(
              fontSize: 11,
              color: colorScheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
        ),
      ],
    );
  }
}