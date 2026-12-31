import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/book.dart';
import '../models/experiment_models.dart';
import '../services/experiment_session_controller.dart';
import '../services/experimental_book_set_builder.dart';
import '../services/local_book_service.dart';

/// Ecranul de listă (ListExperimentScreen): afișează câte un card complet
/// pentru fiecare carte din setul alocat, numerotat de la 0, cu starea
/// "Interesat" / "Respins", istoric de match-uri, link de cumpărare și
/// sarcina finală de alegere a unei singure cărți dintre Match-uri.
class ListExperimentScreen extends StatefulWidget {
  final int? bookLimit;
  final VoidCallback? onCompleted;

  const ListExperimentScreen({
    super.key,
    this.bookLimit,
    this.onCompleted,
  });

  @override
  State<ListExperimentScreen> createState() => _ListExperimentScreenState();
}

class _ListExperimentScreenState extends State<ListExperimentScreen> {
  static const int minMatchesForFinalChoice = 2;

  final ExperimentSessionController _sessionController =
  ExperimentSessionController();
  final LocalBookService _bookService = LocalBookService();

  List<Book> _books = [];
  List<Book> _matchHistory = [];
  final Map<String, bool> _decisionsByBookId = {};
  final Map<String, DateTime> _cardFirstSeenAt = {};
  String? _selectedPurchaseBookId;
  bool _isLoading = true;
  bool _isSubmittingFinalChoice = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadBooks();
  }

  String? _statusLabelForBook(Book book) {
    final bool? decision = _decisionsByBookId[book.stringId];
    if (decision == true) return 'Interesat';
    if (decision == false) return 'Respins';
    return null;
  }

  void _ensureCardTimerStarted(Book book) {
    if (book.stringId.isEmpty) return;
    if (_cardFirstSeenAt.containsKey(book.stringId)) return;

    _cardFirstSeenAt[book.stringId] = DateTime.now();
    _sessionController.startDecisionTimer(book.stringId);
  }

  void _refreshMatchHistory() {
    if (!mounted) return;
    final matchedIds = _decisionsByBookId.entries
        .where((entry) => entry.value == true)
        .map((entry) => entry.key)
        .toSet();

    setState(() {
      _matchHistory = _books
          .where(
            (b) => b.stringId.isNotEmpty && matchedIds.contains(b.stringId),
      )
          .toList();
    });
  }

  bool _hasEvaluatedAllBooks() {
    if (_books.isEmpty) return false;
    return _books.every((b) => _decisionsByBookId.containsKey(b.stringId));
  }

  List<Book> _matchedBooksForFinalChoice() {
    return _books
        .where(
          (b) => b.stringId.isNotEmpty && _decisionsByBookId[b.stringId] == true,
    )
        .toList();
  }

  Future<void> _confirmFinalPurchaseAndContinue(String selectedBookId) async {
    if (_isSubmittingFinalChoice) return;
    setState(() => _isSubmittingFinalChoice = true);

    try {
      _sessionController.stopDecisionTimer();
      await _sessionController.finishInterfaceTaskTimer(
        ExperimentInterfaceType.list,
      );
      await _sessionController.setSelectedPurchaseBook(
        interfaceType: ExperimentInterfaceType.list,
        bookId: selectedBookId,
      );
      if (!mounted) return;
      widget.onCompleted?.call();
    } finally {
      if (mounted) {
        setState(() => _isSubmittingFinalChoice = false);
      }
    }
  }

  Future<void> _loadBooks() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final perSet = (widget.bookLimit != null && widget.bookLimit! > 0)
          ? widget.bookLimit!
          : ExperimentalBookSetBuilder.targetSetSize;

      final items = await _bookService.getExperimentalBooksForInterface(
        interfaceType: ExperimentInterfaceType.list,
        perSetCount: perSet,
      );
      if (!mounted) return;

      _decisionsByBookId.clear();
      _cardFirstSeenAt.clear();
      _sessionController.stopDecisionTimer();
      for (final b in items) {
        b.isMatched = false;
      }

      setState(() {
        _books = items;
        _matchHistory = [];
        _selectedPurchaseBookId = null;
        _isLoading = false;
      });

      if (_books.isNotEmpty) {
        _sessionController.startInterfaceTaskTimer(ExperimentInterfaceType.list);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Nu s-a putut încărca catalogul din JSON: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _openPurchaseUrl(Book book) async {
    if (_decisionsByBookId[book.stringId] == false) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ai respins această carte — nu mai poate fi cumpărată.'),
        ),
      );
      return;
    }

    final String rawUrl = (book.url ?? '').trim();
    if (rawUrl.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Această carte nu are un link de cumpărare în catalog.'),
        ),
      );
      return;
    }

    final Uri? uri = Uri.tryParse(rawUrl);
    final bool isValid =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');

    if (!isValid ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nu s-a putut deschide linkul de cumpărare.'),
        ),
      );
    }
  }

  Future<void> _applyDecisionState(Book book, bool isMatched) async {
    if (book.stringId.isNotEmpty) {
      _decisionsByBookId[book.stringId] = isMatched;
    }
    book.isMatched = isMatched;

    if (!isMatched) {
      _matchHistory.removeWhere((item) => item.stringId == book.stringId);
      if (_selectedPurchaseBookId == book.stringId) {
        _selectedPurchaseBookId = null;
      }
    }
    setState(() {});

    // Dacă utilizatorul a apăsat direct butonul fără o interacțiune anterioară
    // înregistrată pe card, sincronizăm timer-ul doar ca fallback minim.
    if (!_cardFirstSeenAt.containsKey(book.stringId) &&
        _sessionController.activeBookId != book.stringId) {
      _sessionController.startDecisionTimer(book.stringId);
    }

    await _bookService.markAsSwiped(book.stringId, isMatched);
    await _sessionController.recordDecision(
      book: book,
      interfaceType: ExperimentInterfaceType.list,
      isMatched: isMatched,
      minValidDecisionMs: 200,
    );
    _refreshMatchHistory();
  }

  Widget _buildFinalPurchaseChoiceCard(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final allEvaluated = _hasEvaluatedAllBooks();
    final matchedBooks = _matchedBooksForFinalChoice();
    final hasEnoughMatches = matchedBooks.length >= minMatchesForFinalChoice;
    final canSelectFinalBook = allEvaluated && hasEnoughMatches;
    final validSelectedId =
    matchedBooks.any((b) => b.stringId == _selectedPurchaseBookId)
        ? _selectedPurchaseBookId
        : null;
    final canContinue =
        canSelectFinalBook && validSelectedId != null && !_isSubmittingFinalChoice;

    String helperMessage;
    if (!allEvaluated) {
      final evaluatedCount = _books
          .where((b) => _decisionsByBookId.containsKey(b.stringId))
          .length;
      helperMessage =
      'Evaluează mai întâi toate cărțile din listă ($evaluatedCount/${_books.length}) și marchează cel puțin $minMatchesForFinalChoice cărți cu Match.';
    } else if (!hasEnoughMatches) {
      helperMessage =
      'Ai marcat ${matchedBooks.length} cărți cu Match. Marchează cel puțin $minMatchesForFinalChoice cărți cu Match pentru a alege cartea pe care ai cumpăra-o.';
    } else {
      helperMessage =
      'Ai ales ${matchedBooks.length} cărți cu Match. Selectează o singură carte pe care ai cumpăra-o pentru a putea continua.';
    }

    return Card(
      margin: const EdgeInsets.only(top: 4, bottom: 16),
      elevation: 0,
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Alege cartea pe care ai cumpăra-o',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              helperMessage,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: validSelectedId,
              isExpanded: true,
              hint: const Text('Selectează o carte dintre Match-uri'),
              items: canSelectFinalBook
                  ? matchedBooks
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
                  .toList()
                  : const [],
              onChanged: (canSelectFinalBook && !_isSubmittingFinalChoice)
                  ? (value) => setState(() => _selectedPurchaseBookId = value)
                  : null,
            ),
            if (widget.onCompleted != null) ...[
              const SizedBox(height: 14),
              FilledButton(
                onPressed: canContinue
                    ? () => _confirmFinalPurchaseAndContinue(validSelectedId)
                    : null,
                child: _isSubmittingFinalChoice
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

  void _showMatchHistorySheet() {
    _refreshMatchHistory();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        final textTheme = Theme.of(sheetContext).textTheme;

        return DraggableScrollableSheet(
          initialChildSize: 0.68,
          minChildSize: 0.35,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colorScheme.onSurface.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Istoric Match-uri (${_matchHistory.length})',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const Divider(),
                  Expanded(
                    child: _matchHistory.isEmpty
                        ? Center(
                      child: Text(
                        'Încă nu ai dat match la nicio carte.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurface
                              .withValues(alpha: 0.7),
                        ),
                      ),
                    )
                        : ListView.separated(
                      controller: scrollController,
                      itemCount: _matchHistory.length,
                      separatorBuilder: (_, __) =>
                      const SizedBox(height: 10),
                      itemBuilder: (_, index) {
                        final book = _matchHistory[index];
                        final hasUrl = (book.url ?? '').trim().isNotEmpty;

                        return Card(
                          elevation: 0,
                          color: colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.45),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: colorScheme.outlineVariant,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                _buildMiniCover(sheetContext, book),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        book.title,
                                        style: textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      if (book.author
                                          .trim()
                                          .isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          'de ${book.author.trim()}',
                                          style: textTheme.bodySmall
                                              ?.copyWith(
                                            color: colorScheme.onSurface
                                                .withValues(alpha: 0.75),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      FilledButton.tonalIcon(
                                        onPressed: () =>
                                            _openPurchaseUrl(book),
                                        icon: const Icon(
                                          Icons.shopping_cart_outlined,
                                          size: 16,
                                        ),
                                        label: Text(
                                          hasUrl
                                              ? 'Cumpără cartea'
                                              : 'Fără link disponibil',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMiniCover(BuildContext context, Book book) {
    final colorScheme = Theme.of(context).colorScheme;
    final cover = (book.coverUrl ?? '').trim();

    Widget fallback() => Container(
      width: 48,
      height: 68,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.menu_book_rounded,
        color: colorScheme.onSurface.withValues(alpha: 0.5),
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

  Widget _buildCover(BuildContext context, Book book) {
    final colorScheme = Theme.of(context).colorScheme;
    final cover = (book.coverUrl ?? '').trim();

    Widget placeholder() => Container(
      height: 230,
      width: double.infinity,
      color: colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.menu_book_rounded,
        size: 64,
        color: colorScheme.onSurface.withValues(alpha: 0.45),
      ),
    );

    if (cover.isEmpty) return placeholder();

    final imageWidget =
    (cover.startsWith('http://') || cover.startsWith('https://'))
        ? Image.network(
      cover,
      height: 230,
      width: double.infinity,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => placeholder(),
    )
        : Image.asset(
      cover,
      height: 230,
      width: double.infinity,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => placeholder(),
    );

    return Container(
      width: double.infinity,
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      child: imageWidget,
    );
  }

  Widget _sectionHeading(BuildContext context, String text) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(
        text,
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }

  String _emojiForMetaLabel(String label) {
    switch (label.toLowerCase()) {
      case 'vibe':
        return '✨';
      case 'tip relație':
        return '💞';
      case 'limbaj al iubirii':
        return '🌹';
      case 'icebreaker':
        return '💌';
      default:
        return '📌';
    }
  }

  Widget _metaItem(BuildContext context, String label, String? value) {
    final clean = (value ?? '').trim();
    if (clean.isEmpty) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final emoji = _emojiForMetaLabel(label);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurface,
            height: 1.4,
          ),
          children: [
            TextSpan(
              text: '$emoji $label: ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: clean),
          ],
        ),
      ),
    );
  }

  Widget _flagList(
      BuildContext context, {
        required String title,
        required List<String> flags,
        required Color accent,
        required IconData icon,
      }) {
    if (flags.isEmpty) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 6),
              Text(
                title,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...flags.map(
                (item) => Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: accent.withValues(alpha: 0.30)),
              ),
              child: Text(
                item,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface,
                  height: 1.35,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullBookCardContent(
      BuildContext context,
      Book book, {
        required int displayNumber,
      }) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final tagline = (book.tagline ?? '').trim();
    final bio = (book.bio ?? '').trim();
    final description = (book.description ?? '').trim();
    final icebreaker = (book.icebreaker ?? '').trim();
    final url = (book.url ?? '').trim();
    final String? statusText = _statusLabelForBook(book);
    final bool? decision = _decisionsByBookId[book.stringId];
    final bool isRejected = decision == false;

    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '#$displayNumber • ID: ${book.stringId.isNotEmpty ? book.stringId : '-'}',
                style: textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (statusText != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: (decision == true ? Colors.green : Colors.redAccent)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color:
                          decision == true ? Colors.green : Colors.redAccent,
                        ),
                      ),
                      child: Text(
                        statusText,
                        style: textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: decision == true
                              ? Colors.green
                              : Colors.redAccent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (book.rating != null) ...[
                    const Icon(
                      Icons.star,
                      color: Colors.amber,
                      size: 18,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      book.rating!.toString(),
                      style: textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            book.title,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          if (book.author.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Autor: ${book.author.trim()}',
              style: textTheme.titleMedium?.copyWith(
                color: colorScheme.primary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          if (book.genres.isNotEmpty) ...[
            _sectionHeading(context, 'Genuri'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: book.genres
                  .map(
                    (g) => Chip(
                  label: Text(g),
                  visualDensity: VisualDensity.compact,
                ),
              )
                  .toList(),
            ),
          ],
          if (description.isNotEmpty) ...[
            _sectionHeading(context, 'Descriere'),
            Text(
              description,
              style: textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ],
          if (tagline.isNotEmpty) ...[
            _sectionHeading(context, 'Tagline'),
            Text(
              '„$tagline”',
              style: textTheme.bodyMedium?.copyWith(
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
          ],
          if (bio.isNotEmpty) ...[
            _sectionHeading(context, 'Bio'),
            Text(
              bio,
              style: textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ],
          if ((book.vibe ?? '').trim().isNotEmpty ||
              (book.relationshipType ?? '').trim().isNotEmpty ||
              (book.loveLanguage ?? '').trim().isNotEmpty) ...[
            _sectionHeading(context, 'Profil & Relație'),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _metaItem(context, 'Vibe', book.vibe),
                  _metaItem(
                    context,
                    'Tip relație',
                    book.relationshipType,
                  ),
                  _metaItem(
                    context,
                    'Limbaj al iubirii',
                    book.loveLanguage,
                  ),
                ],
              ),
            ),
          ],
          _flagList(
            context,
            title: 'Green flags',
            flags: book.greenFlags,
            accent: Colors.green,
            icon: Icons.check_circle_outline,
          ),
          _flagList(
            context,
            title: 'Red flags',
            flags: book.redFlags,
            accent: Colors.redAccent,
            icon: Icons.warning_amber_rounded,
          ),
          if (icebreaker.isNotEmpty) ...[
            _sectionHeading(context, 'Icebreaker'),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                icebreaker,
                style: textTheme.bodyMedium?.copyWith(height: 1.4),
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isRejected ? null : () => _openPurchaseUrl(book),
              icon: const Icon(Icons.shopping_cart_outlined),
              label: Text(
                isRejected
                    ? 'Respins • cumpărare indisponibilă'
                    : (url.isNotEmpty
                    ? 'Deschide linkul de cumpărare'
                    : 'Link indisponibil'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _loadBooks,
                icon: const Icon(Icons.refresh),
                label: const Text('Reîncearcă'),
              ),
            ],
          ),
        ),
      );
    }

    if (_books.isEmpty) {
      return const Center(
        child: Text('Nu există cărți în catalogul local.'),
      );
    }

    final allEvaluated = _hasEvaluatedAllBooks();
    final matchedBooks = _matchedBooksForFinalChoice();
    final hasEnoughMatches = matchedBooks.length >= minMatchesForFinalChoice;
    final canSelectFinalBook = allEvaluated && hasEnoughMatches;
    final validSelectedId =
    matchedBooks.any((b) => b.stringId == _selectedPurchaseBookId)
        ? _selectedPurchaseBookId
        : null;
    final canContinue =
        canSelectFinalBook && validSelectedId != null && !_isSubmittingFinalChoice;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Listă (${_books.length})',
                  style: textTheme.labelLarge?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: _showMatchHistorySheet,
                      icon: const Icon(Icons.history, size: 18),
                      label: Text('Match-uri (${_matchHistory.length})'),
                    ),
                    if (widget.onCompleted != null)
                      TextButton(
                        onPressed: canContinue
                            ? () => _confirmFinalPurchaseAndContinue(validSelectedId)
                            : null,
                        child: const Text('Continuă'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: _books.length + 1,
              itemBuilder: (context, index) {
                if (index == _books.length) {
                  return _buildFinalPurchaseChoiceCard(context);
                }

                final book = _books[index];
                final bool? decision = _decisionsByBookId[book.stringId];

                return Listener(
                  onPointerDown: (_) => _ensureCardTimerStarted(book),
                  child: Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    elevation: 0,
                    color: colorScheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: colorScheme.outlineVariant),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildCover(context, book),
                        _buildFullBookCardContent(
                          context,
                          book,
                          displayNumber: index,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      _applyDecisionState(book, false),
                                  icon: Icon(Icons.close_rounded,color: Colors.blue[900]),
                                  label: Text(
                                    decision == false ? 'Respins' : 'Respinge',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () =>
                                      _applyDecisionState(book, true),
                                  icon: const Icon(Icons.favorite_rounded,color: Colors.red),
                                  label: Text(
                                    decision == true ? 'Interesat' : 'Match',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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
}
