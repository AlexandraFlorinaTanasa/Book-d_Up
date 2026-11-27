import 'package:flutter/material.dart';
import '../models/book.dart';

class BookCardWidget extends StatelessWidget {
  final Book book;
  final bool scrollable;
  final ScrollController? scrollController;

  const BookCardWidget({
    super.key,
    required this.book,
    this.scrollable = false,
    this.scrollController,
  });

  Widget _buildCoverImage(BuildContext context, {required double height}) {
    final colorScheme = Theme.of(context).colorScheme;
    final rawCover = book.coverUrl?.trim() ?? '';

    Widget fallback() => Container(
      height: height,
      width: double.infinity,
      color: colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.menu_book_rounded,
        size: 72,
        color: colorScheme.onSurface.withValues(alpha: 0.45),
      ),
    );

    if (rawCover.isEmpty) return fallback();

    if (rawCover.startsWith('http://') || rawCover.startsWith('https://')) {
      return Image.network(
        rawCover,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback(),
      );
    }

    return Image.asset(
      rawCover,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => fallback(),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Text(
        title,
        style: textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildMetaRow(
      BuildContext context, {
        required String label,
        required String? value,
      }) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: RichText(
        text: TextSpan(
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurface.withValues(alpha: 0.88),
            height: 1.4,
          ),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: trimmed),
          ],
        ),
      ),
    );
  }

  Widget _buildFlagChips(
      BuildContext context, {
        required String label,
        required List<String> items,
        required IconData icon,
        required Color badgeColor,
      }) {
    if (items.isEmpty) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(icon, size: 16, color: badgeColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: items
              .map(
                (item) => Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: badgeColor.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                item,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
            ),
          )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildDetailsContent(BuildContext context, {required bool compact}) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final tagline = (book.tagline ?? '').trim();
    final bio = (book.bio ?? '').trim();
    final description = (book.description ?? '').trim();
    final icebreaker = (book.icebreaker ?? '').trim();

    return Padding(
      padding: compact ? EdgeInsets.zero : const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            book.title,
            maxLines: compact ? 2 : null,
            overflow: compact ? TextOverflow.ellipsis : TextOverflow.visible,
            style: textTheme.headlineSmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (book.author.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'de ${book.author}',
              maxLines: compact ? 1 : null,
              overflow: compact ? TextOverflow.ellipsis : TextOverflow.visible,
              style: textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.75),
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          if (tagline.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '„$tagline”',
              maxLines: compact ? 2 : null,
              overflow: compact ? TextOverflow.ellipsis : TextOverflow.visible,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (book.rating != null || book.genres.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (book.rating != null) ...[
                  const Icon(Icons.star, color: Colors.amber, size: 20),
                  const SizedBox(width: 4),
                  Text(
                    book.rating!.toStringAsFixed(1),
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (book.genres.isNotEmpty) const SizedBox(width: 12),
                ],
                if (book.genres.isNotEmpty)
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: (compact ? book.genres.take(3) : book.genres)
                          .map(
                            (genre) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            genre,
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      )
                          .toList(),
                    ),
                  ),
              ],
            ),
          ],
          if (!compact) ...[
            if (bio.isNotEmpty) ...[
              _buildSectionTitle(context, 'Bio'),
              Text(
                bio,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.9),
                  height: 1.45,
                ),
              ),
            ],
            if (description.isNotEmpty && description != bio) ...[
              _buildSectionTitle(context, 'Descriere'),
              Text(
                description,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.9),
                  height: 1.45,
                ),
              ),
            ],
            _buildMetaRow(context, label: 'Vibe', value: book.vibe),
            _buildMetaRow(
              context,
              label: 'Tip relație',
              value: book.relationshipType,
            ),
            _buildMetaRow(
              context,
              label: 'Limbaj de iubire',
              value: book.loveLanguage,
            ),
            _buildFlagChips(
              context,
              label: 'Green flags',
              items: book.greenFlags,
              icon: Icons.check_circle_outline,
              badgeColor: Colors.green,
            ),
            _buildFlagChips(
              context,
              label: 'Red flags',
              items: book.redFlags,
              icon: Icons.warning_amber_rounded,
              badgeColor: Colors.redAccent,
            ),
            if (icebreaker.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Icebreaker',
                      style: textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      icebreaker,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurface,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: scrollable
            ? SingleChildScrollView(
          controller: scrollController,
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildCoverImage(context, height: 240),
              _buildDetailsContent(context, compact: false),
            ],
          ),
        )
            : Stack(
          children: [
            Positioned.fill(
              child: _buildCoverImage(context, height: double.infinity),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      colorScheme.surface.withValues(alpha: 0.92),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.48, 1.0],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: _buildDetailsContent(context, compact: true),
            ),
          ],
        ),
      ),
    );
  }
}