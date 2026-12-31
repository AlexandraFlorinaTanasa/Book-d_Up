import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/book.dart';
import '../models/experiment_models.dart';
import '../services/experiment_session_controller.dart';
import '../services/experimental_book_set_builder.dart';
import '../services/local_book_service.dart';

class SwipeExperimentScreen extends StatefulWidget {
  final int? bookLimit;
  final VoidCallback? onCompleted;
  final bool enableGenreRecommendation;
  final int minMatchesForFinalChoice;

  const SwipeExperimentScreen({
    super.key,
    this.bookLimit,
    this.onCompleted,
    this.enableGenreRecommendation = false,
    this.minMatchesForFinalChoice = 2,
  });

  @override
  State<SwipeExperimentScreen> createState() => _SwipeExperimentScreenState();
}

class _SwipeExperimentScreenState extends State<SwipeExperimentScreen> {
  final ExperimentSessionController _sessionController =
  ExperimentSessionController();
  final LocalBookService _bookService = LocalBookService();
  final ScrollController _scrollController = ScrollController();

  List<Book> _books = [];
  List<Book> _matches = [];
  final Map<String, bool> _decisions = {};
  String? _selectedPurchaseBookId;
  int _index = 0;
  bool _loading = true;
  bool _busy = false;
  bool _submittingFinalChoice = false;
  double _dx = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _refreshSwipeMatches() {
    if (!mounted) return;
    final matchedIds = _decisions.entries
        .where((e) => e.value == true)
        .map((e) => e.key)
        .toSet();

    setState(() {
      _matches = _books
          .where((b) => b.stringId.isNotEmpty && matchedIds.contains(b.stringId))
          .toList();
    });
  }

  List<Book> _candidateBooksForFinalChoice() {
    final matched =
    _books.where((b) => _decisions[b.stringId] == true).toList();
    return matched.isNotEmpty ? matched : _books;
  }

  Future<void> _confirmFinalPurchaseAndContinue(String selectedBookId) async {
    if (_submittingFinalChoice) return;
    setState(() => _submittingFinalChoice = true);

    try {
      _sessionController.stopDecisionTimer();
      await _sessionController.finishInterfaceTaskTimer(
        ExperimentInterfaceType.swipe,
      );
      await _sessionController.setSelectedPurchaseBook(
        interfaceType: ExperimentInterfaceType.swipe,
        bookId: selectedBookId,
      );
      if (!mounted) return;
      widget.onCompleted?.call();
    } finally {
      if (mounted) {
        setState(() => _submittingFinalChoice = false);
      }
    }
  }

  /// Calculează ponderea fiecărui gen din cărțile marcate cu Match în sesiunea curentă.
  Map<String, int> _buildGenreWeights(List<Book> matchedBooks) {
    final Map<String, int> weights = {};
    for (final book in matchedBooks) {
      for (final rawGenre in book.genres) {
        final genre = rawGenre.trim().toLowerCase();
        if (genre.isNotEmpty) {
          weights[genre] = (weights[genre] ?? 0) + 1;
        }
      }
    }
    return weights;
  }

  /// Scorul unei cărți pe baza potrivirii genurilor cu profilul de Match-uri.
  double _genreScoreForBook(Book book, Map<String, int> genreWeights) {
    if (genreWeights.isEmpty || book.genres.isEmpty) return 0.0;

    int matchedWeightSum = 0;
    for (final rawGenre in book.genres) {
      final genre = rawGenre.trim().toLowerCase();
      matchedWeightSum += genreWeights[genre] ?? 0;
    }

    return matchedWeightSum / book.genres.length;
  }

  /// Reordonează doar cărțile rămase după indexul curent, păstrând stabilitatea la egalitate.
  List<Book> _reorderRemainingByGenres(
      List<Book> remaining,
      List<Book> matchedBooks,
      ) {
    if (remaining.length <= 1 || matchedBooks.isEmpty) {
      return remaining;
    }

    final weights = _buildGenreWeights(matchedBooks);
    if (weights.isEmpty) return remaining;

    final indexed = remaining.asMap().entries.toList();
    indexed.sort((a, b) {
      final scoreA = _genreScoreForBook(a.value, weights);
      final scoreB = _genreScoreForBook(b.value, weights);
      final byScore = scoreB.compareTo(scoreA);
      if (byScore != 0) return byScore;
      return a.key.compareTo(b.key);
    });

    return indexed.map((entry) => entry.value).toList();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final perSet = (widget.bookLimit != null && widget.bookLimit! > 0)
          ? widget.bookLimit!
          : ExperimentalBookSetBuilder.targetSetSize;

      final items = await _bookService.getExperimentalBooksForInterface(
        interfaceType: ExperimentInterfaceType.swipe,
        perSetCount: perSet,
      );
      if (!mounted) return;

      _decisions.clear();
      for (final b in items) {
        b.isMatched = false;
      }

      setState(() {
        _books = items;
        _matches = [];
        _selectedPurchaseBookId = null;
        _index = 0;
        _dx = 0;
        _loading = false;
      });

      if (_books.isNotEmpty) {
        _sessionController.startInterfaceTaskTimer(ExperimentInterfaceType.swipe);
        _sessionController.startDecisionTimer(_books.first.stringId);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Eroare la încărcare: $e';
        _loading = false;
      });
    }
  }

  Future<void> _openUrl(Book book) async {
    final raw = (book.url ?? '').trim();
    final uri = Uri.tryParse(raw);
    if (raw.isEmpty ||
        uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Linkul de cumpărare nu este disponibil.')),
      );
    }
  }

  Future<void> _decide(bool matched) async {
    if (_busy || _index >= _books.length) return;
    setState(() => _busy = true);

    final book = _books[_index];
    try {
      if (_sessionController.activeBookId != book.stringId) {
        _sessionController.startDecisionTimer(book.stringId);
      }

      if (book.stringId.isNotEmpty) {
        _decisions[book.stringId] = matched;
      }
      book.isMatched = matched;

      await _bookService.markAsSwiped(book.stringId, matched);
      await _sessionController.recordDecision(
        book: book,
        interfaceType: ExperimentInterfaceType.swipe,
        isMatched: matched,
      );

      if (!mounted) return;
      _refreshSwipeMatches();

      final next = _index + 1;
      List<Book> updatedBooks = _books;

      if (widget.enableGenreRecommendation && next < _books.length - 1) {
        final alreadySeen = _books.sublist(0, next);
        final remaining = _books.sublist(next);
        final reorderedRemaining = _reorderRemainingByGenres(
          remaining,
          _matches,
        );
        updatedBooks = [...alreadySeen, ...reorderedRemaining];
      }

      setState(() {
        _books = updatedBooks;
        _index = next;
        _dx = 0;
        _busy = false;
      });

      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }

      if (next < _books.length) {
        _sessionController.startDecisionTimer(_books[next].stringId);
      }
    } finally {
      if (mounted && _busy) {
        setState(() => _busy = false);
      }
    }
  }

  Widget _buildFinalPurchaseChoiceCard(BuildContext context) {
    final theme = Theme.of(context);
    final candidates = _candidateBooksForFinalChoice();
    final matchedCount = _matches.length;
    final hasEnoughMatches = matchedCount >= widget.minMatchesForFinalChoice;
    final validSelectedId =
    candidates.any((b) => b.stringId == _selectedPurchaseBookId)
        ? _selectedPurchaseBookId
        : null;

    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Setul de swipe s-a încheiat.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _openMatchesSheet,
              child: Text('Match-uri (${_matches.length})'),
            ),
            const SizedBox(height: 16),
            Text(
              'Alege cartea pe care ai cumpăra-o',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasEnoughMatches
                  ? 'Selectează o singură carte dintre cele marcate cu Match pentru a putea continua.'
                  : 'Ai selectat $matchedCount match-uri (minim ${widget.minMatchesForFinalChoice} recomandate); alege o carte din opțiunile disponibile pentru a continua.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: validSelectedId,
              isExpanded: true,
              hint: const Text('Selectează o carte'),
              items: candidates
                  .where((b) => b.stringId.isNotEmpty)
                  .map(
                    (b) => DropdownMenuItem<String>(
                  value: b.stringId,
                  child: Text(
                    b.author.trim().isNotEmpty
                        ? '${b.title} — ${b.author.trim()}'
                        : b.title,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
                  .toList(),
              onChanged: _submittingFinalChoice
                  ? null
                  : (value) {
                setState(() => _selectedPurchaseBookId = value);
              },
            ),
            if (widget.onCompleted != null) ...[
              const SizedBox(height: 14),
              FilledButton(
                onPressed: (validSelectedId != null && !_submittingFinalChoice)
                    ? () => _confirmFinalPurchaseAndContinue(validSelectedId)
                    : null,
                child: _submittingFinalChoice
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Text('Continuă'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _miniCoverWidget(BuildContext context, Book book) {
    final theme = Theme.of(context);
    final cover = (book.coverUrl ?? '').trim();

    Widget fallback() => Container(
      width: 48,
      height: 68,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.menu_book_rounded,
        size: 24,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
      ),
    );

    if (cover.isEmpty) return fallback();

    final image = (cover.startsWith('http://') || cover.startsWith('https://'))
        ? Image.network(
      cover,
      width: 48,
      height: 68,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => fallback(),
    )
        : Image.asset(
      cover,
      width: 48,
      height: 68,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => fallback(),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: image,
    );
  }

  void _openMatchesSheet() {
    _refreshSwipeMatches();

    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Match-uri (${_matches.length})',
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(),
            if (_matches.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('Niciun match încă.')),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _matches.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final b = _matches[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: _miniCoverWidget(ctx, b),
                      title: Text(b.title),
                      subtitle: Text(b.author),
                      trailing: FilledButton.tonal(
                        onPressed: () => _openUrl(b),
                        child: const Text('Cumpără'),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _coverWidget(BuildContext context, Book book) {
    final theme = Theme.of(context);
    final cover = (book.coverUrl ?? '').trim();

    Widget fallback() => Container(
      height: 220,
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.menu_book_rounded,
        size: 52,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
      ),
    );

    if (cover.isEmpty) return fallback();

    final image = (cover.startsWith('http://') || cover.startsWith('https://'))
        ? Image.network(
      cover,
      height: 220,
      width: double.infinity,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => fallback(),
    )
        : Image.asset(
      cover,
      height: 220,
      width: double.infinity,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => fallback(),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        padding: const EdgeInsets.all(8),
        child: image,
      ),
    );
  }

  Widget _metaRow(BuildContext context, String emoji, String label, String? val) {
    final text = (val ?? '').trim();
    if (text.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          style: Theme.of(context).textTheme.bodyMedium,
          children: [
            TextSpan(
              text: '$emoji $label: ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: text),
          ],
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, Book book, int cardNumber) {
    final theme = Theme.of(context);
    final bool? decision = _decisions[book.stringId];
    final String? status = decision == true
        ? 'Interesat'
        : (decision == false ? 'Respins' : null);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('#$cardNumber', style: theme.textTheme.labelMedium),
                if (status != null)
                  Chip(
                    label: Text(status),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            _coverWidget(context, book),
            const SizedBox(height: 12),
            Text(
              book.title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            if (book.author.trim().isNotEmpty)
              Text(
                book.author.trim(),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            if (book.rating != null) ...[
              const SizedBox(height: 6),
              Text('⭐ ${book.rating}'),
            ],
            if ((book.description ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(book.description!.trim()),
            ],
            if ((book.tagline ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                '„${book.tagline!.trim()}”',
                style: const TextStyle(fontStyle: FontStyle.italic),
              ),
            ],
            if ((book.bio ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(book.bio!.trim()),
            ],
            const SizedBox(height: 12),
            _metaRow(context, '✨', 'Vibe', book.vibe),
            _metaRow(context, '💞', 'Tip relație', book.relationshipType),
            _metaRow(context, '🌹', 'Limbaj al iubirii', book.loveLanguage),
            if (book.greenFlags.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Green flags',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
              ...book.greenFlags.map((f) => Text('• $f')),
            ],
            if (book.redFlags.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Red flags',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.redAccent,
                ),
              ),
              ...book.redFlags.map((f) => Text('• $f')),
            ],
            if ((book.icebreaker ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(book.icebreaker!.trim()),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: Text(_error!));
    }
    if (_books.isEmpty) {
      return const Center(child: Text('Nu există cărți.'));
    }
    if (_index >= _books.length) {
      return SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: _buildFinalPurchaseChoiceCard(context),
          ),
        ),
      );
    }

    final book = _books[_index];
    final bool? activeDecision = _decisions[book.stringId];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('$_index / ${_books.length}'),
                TextButton.icon(
                  onPressed: _openMatchesSheet,
                  icon: const Icon(Icons.favorite, size: 16),
                  label: Text('Match-uri (${_matches.length})'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: GestureDetector(
                onHorizontalDragUpdate: (d) {
                  if (!_busy) setState(() => _dx += d.delta.dx);
                },
                onHorizontalDragEnd: (d) {
                  if (_busy) return;
                  if (_dx > 110) {
                    _decide(true);
                  } else if (_dx < -110) {
                    _decide(false);
                  } else {
                    setState(() => _dx = 0);
                  }
                },
                child: Transform.translate(
                  offset: Offset(_dx, 0),
                  child: Transform.rotate(
                    angle: (_dx / 450).clamp(-0.2, 0.2),
                    child: _buildCard(context, book, _index),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _decide(false),
                    icon: Icon(Icons.close_rounded, color: Colors.blue[900]),
                    label: Text(
                      activeDecision == false ? 'Respins' : 'Respinge',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : () => _decide(true),
                    icon: const Icon(Icons.favorite_rounded,color: Colors.red),
                    label: Text(
                      activeDecision == true ? 'Interesat' : 'Match',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
