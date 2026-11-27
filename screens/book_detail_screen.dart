import 'package:flutter/material.dart';
import '../models/book.dart';

class BookDetailScreen extends StatelessWidget {
  final Book book;
  final Future<void> Function(String url)? onOpenExternalUrl;

  const BookDetailScreen({
    super.key,
    required this.book,
    this.onOpenExternalUrl,
  });

  bool _isNetworkUrl(String value) {
    return value.startsWith('http://') || value.startsWith('https://');
  }

  Widget _buildCoverWidget(String cover) {
    if (_isNetworkUrl(cover)) {
      return Image.network(
        cover,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildCoverFallback(),
      );
    }

    return Image.asset(
      cover,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _buildCoverFallback(),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 6),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildMetaItem(
      BuildContext context, {
        required String label,
        required String? value,
      }) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: RichText(
        text: TextSpan(
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            height: 1.45,
          ),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: trimmed),
          ],
        ),
      ),
    );
  }

  Widget _buildFlagsSection(
      BuildContext context, {
        required String title,
        required List<String> flags,
        required Color color,
        required IconData icon,
      }) {
    if (flags.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: flags
              .map(
                (flag) => Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withValues(alpha: 0.35)),
              ),
              child: Text(
                flag,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          )
              .toList(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cover = (book.coverUrl ?? '').trim();
    final hasValidCover = cover.isNotEmpty;
    final bioText = (book.bio ?? '').trim();
    final descriptionText = (book.description ?? '').trim();
    final icebreakerText = (book.icebreaker ?? '').trim();
    final urlText = (book.url ?? '').trim();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          book.title.isNotEmpty ? book.title : 'Detalii carte',
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: SizedBox(
                height: 340,
                width: 230,
                child: InteractiveViewer(
                  boundaryMargin: const EdgeInsets.all(20.0),
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: hasValidCover
                        ? _buildCoverWidget(cover)
                        : _buildCoverFallback(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'Atinge cu două degete sau glisează pentru a mări coperta',
                style: TextStyle(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              book.title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            if (book.author.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                book.author,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.grey.shade700,
                ),
              ),
            ],
            if (book.rating != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.star, color: Colors.amber, size: 20),
                  const SizedBox(width: 4),
                  Text(
                    book.rating!.toStringAsFixed(2),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
            if (book.tagline != null && book.tagline!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                '„${book.tagline!.trim()}”',
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  fontSize: 14,
                ),
              ),
            ],
            if (book.genres.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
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
            if (bioText.isNotEmpty) ...[
              _buildSectionTitle(context, 'Bio'),
              Text(
                bioText,
                style: const TextStyle(fontSize: 14.5, height: 1.5),
              ),
            ],
            if (descriptionText.isNotEmpty && descriptionText != bioText) ...[
              _buildSectionTitle(context, 'Descriere'),
              Text(
                descriptionText,
                style: const TextStyle(fontSize: 14.5, height: 1.5),
              ),
            ],
            _buildMetaItem(context, label: 'Vibe', value: book.vibe),
            _buildMetaItem(
              context,
              label: 'Tip relație',
              value: book.relationshipType,
            ),
            _buildMetaItem(
              context,
              label: 'Limbaj de iubire',
              value: book.loveLanguage,
            ),
            _buildFlagsSection(
              context,
              title: 'Green flags',
              flags: book.greenFlags,
              color: Colors.green,
              icon: Icons.check_circle_outline,
            ),
            _buildFlagsSection(
              context,
              title: 'Red flags',
              flags: book.redFlags,
              color: Colors.redAccent,
              icon: Icons.warning_amber_rounded,
            ),
            if (icebreakerText.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primaryContainer
                      .withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Icebreaker',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      icebreakerText,
                      style: const TextStyle(fontSize: 14, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
            if (urlText.isNotEmpty && onOpenExternalUrl != null) ...[
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => onOpenExternalUrl!(urlText),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Deschide pagina cărții'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCoverFallback() {
    return Container(
      color: Colors.grey.shade200,
      alignment: Alignment.center,
      child: const Icon(Icons.book, size: 56, color: Colors.grey),
    );
  }
}