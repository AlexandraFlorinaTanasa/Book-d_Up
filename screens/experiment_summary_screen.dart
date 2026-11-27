import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/experiment_models.dart';
import '../services/experiment_session_controller.dart';
import '../services/export_service.dart';
import '../services/local_book_service.dart';
import 'participant_setup_screen.dart';

class ExperimentSummaryScreen extends StatefulWidget {
  final VoidCallback? onStartNewSession;

  const ExperimentSummaryScreen({
    super.key,
    this.onStartNewSession,
  });

  @override
  State<ExperimentSummaryScreen> createState() =>
      _ExperimentSummaryScreenState();
}

class _ExperimentSummaryScreenState extends State<ExperimentSummaryScreen> {
  final ExperimentSessionController _sessionController =
  ExperimentSessionController();
  final LocalBookService _bookService = LocalBookService();

  bool _isExporting = false;
  bool _isSharing = false;
  bool _hasExported = false;
  bool _isError = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _ensureSessionLoaded();
  }

  Future<void> _ensureSessionLoaded() async {
    if (_sessionController.participantId.isEmpty) {
      await _sessionController.initializeSession();
    }
    if (_bookService.books.isEmpty) {
      await _bookService.loadBooks();
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _generateCsvFiles() async {
    if (_bookService.books.isEmpty) {
      await _bookService.loadBooks();
    }

    await ExportService.exportStudyData(
      books: _bookService.books,
      decisionEvents: _sessionController.decisionEvents,
      scores: _sessionController.scores,
    );
  }

  Future<List<XFile>> _findRecentCsvFiles() async {
    final List<Directory> candidateDirs = [];
    try {
      candidateDirs.add(await getApplicationDocumentsDirectory());
    } catch (_) {}
    try {
      candidateDirs.add(await getTemporaryDirectory());
    } catch (_) {}

    final List<File> foundCsvs = [];
    for (final dir in candidateDirs) {
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File && entity.path.toLowerCase().endsWith('.csv')) {
          foundCsvs.add(entity);
        }
      }
    }

    foundCsvs.sort(
          (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
    );

    // Păstrează cele mai recente fișiere (ex. events și paired).
    return foundCsvs.take(2).map((f) => XFile(f.path)).toList();
  }

  Future<void> _handleExport() async {
    if (_isExporting || _isSharing) return;
    setState(() {
      _isExporting = true;
      _isError = false;
      _statusMessage = null;
    });

    try {
      await _generateCsvFiles();

      if (!mounted) return;
      setState(() {
        _isExporting = false;
        _hasExported = true;
        _isError = false;
        _statusMessage =
        'Fișierele CSV (events și paired) au fost generate local.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isExporting = false;
        _isError = true;
        _statusMessage = 'A apărut o eroare la exportul datelor: $e';
      });
    }
  }

  Future<void> _handleShareCsv() async {
    if (_isExporting || _isSharing) return;
    setState(() {
      _isSharing = true;
      _isError = false;
      _statusMessage = null;
    });

    try {
      await _generateCsvFiles();
      final files = await _findRecentCsvFiles();

      if (!mounted) return;
      if (files.isEmpty) {
        setState(() {
          _isSharing = false;
          _isError = true;
          _statusMessage =
          'Fișierele CSV au fost generate, dar nu au putut fi găsite automat pentru partajare.';
        });
        return;
      }

      final participantId = _sessionController.participantId.isEmpty
          ? 'sesiune'
          : _sessionController.participantId;

      await Share.shareXFiles(
        files,
        subject: 'Rezultate studiu Book\'d Up ($participantId)',
        text: 'Rezultatele sesiunii pseudonimizate ($participantId) în format CSV.',
      );

      if (!mounted) return;
      setState(() {
        _isSharing = false;
        _hasExported = true;
        _isError = false;
        _statusMessage =
        'Meniul de partajare a fost deschis cu fișierele CSV pentru sesiunea $participantId.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSharing = false;
        _isError = true;
        _statusMessage = 'Nu s-au putut partaja fișierele CSV: $e';
      });
    }
  }

  Future<void> _handleRestartSetup() async {
    if (!_hasExported) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Începe o sesiune nouă?'),
          content: const Text(
            'Datele sesiunii curente nu au fost încă exportate sau partajate. Dacă continui, sesiunea curentă va fi resetată.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Anulează'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Resetează și continuă'),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;
    }

    if (widget.onStartNewSession != null) {
      widget.onStartNewSession!.call();
      return;
    }

    await _sessionController.resetSessionData(keepSequence: false);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ParticipantSetupScreen()),
          (route) => false,
    );
  }

  Widget _buildStatusRow({
    required BuildContext context,
    required String label,
    required bool isDone,
    required String detail,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            color: isDone
                ? colorScheme.primary
                : colorScheme.onSurface.withValues(alpha: 0.45),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  detail,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.72),
                  ),
                ),
              ],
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
    final bool isBusy = _isExporting || _isSharing;

    final events = _sessionController.decisionEvents;
    final swipeEventsCount = events
        .where((e) => e.interfaceType == ExperimentInterfaceType.swipe)
        .length;
    final listEventsCount = events
        .where((e) => e.interfaceType == ExperimentInterfaceType.list)
        .length;

    final hasSwipeScore =
    _sessionController.scores.containsKey(ExperimentInterfaceType.swipe);
    final hasListScore =
    _sessionController.scores.containsKey(ExperimentInterfaceType.list);

    final sequenceLabel =
    _sessionController.sequence == ExperimentSequence.swipeFirst
        ? 'SwipeFirst'
        : 'ListFirst';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Finalul sesiunii și export'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                elevation: 0,
                color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: colorScheme.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sesiune încheiată',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Mulțumim pentru participare. Poți exporta sau trimite direct fișierele CSV pentru analiza statistică.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                elevation: 0,
                color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Rezumatul sesiunii',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'ID Participant: ${_sessionController.participantId.isEmpty ? '—' : _sessionController.participantId}',
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Secvență: $sequenceLabel',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.75),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Total decizii înregistrate: ${events.length} (Swipe: $swipeEventsCount • Listă: $listEventsCount)',
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colorScheme.primary,
                        ),
                      ),
                      const Divider(height: 24),
                      _buildStatusRow(
                        context: context,
                        label: 'Interfața Card unic (Swipe)',
                        isDone: swipeEventsCount > 0,
                        detail: swipeEventsCount > 0
                            ? 'Completată ($swipeEventsCount decizii înregistrate)'
                            : 'Nicio decizie înregistrată',
                      ),
                      _buildStatusRow(
                        context: context,
                        label: 'Chestionar post-interfață Swipe',
                        isDone: hasSwipeScore,
                        detail: hasSwipeScore
                            ? 'Satisfacție, NASA-TLX și SUS salvate'
                            : 'Necompletat',
                      ),
                      _buildStatusRow(
                        context: context,
                        label: 'Interfața Listă',
                        isDone: listEventsCount > 0,
                        detail: listEventsCount > 0
                            ? 'Completată ($listEventsCount decizii înregistrate)'
                            : 'Nicio decizie înregistrată',
                      ),
                      _buildStatusRow(
                        context: context,
                        label: 'Chestionar post-interfață Listă',
                        isDone: hasListScore,
                        detail: hasListScore
                            ? 'Satisfacție, NASA-TLX și SUS salvate'
                            : 'Necompletat',
                      ),
                    ],
                  ),
                ),
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isError
                        ? colorScheme.errorContainer.withValues(alpha: 0.5)
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    border: _isError
                        ? Border.all(
                      color: colorScheme.error.withValues(alpha: 0.5),
                    )
                        : null,
                  ),
                  child: Text(
                    _statusMessage!,
                    style: textTheme.bodySmall?.copyWith(
                      color: _isError
                          ? colorScheme.onErrorContainer
                          : colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: isBusy ? null : _handleShareCsv,
                icon: _isSharing
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.share_rounded),
                label: Text(
                  _isSharing
                      ? 'Se pregătește partajarea...'
                      : 'Partajează CSV-urile (Remote)',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: isBusy ? null : _handleExport,
                icon: _isExporting
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.file_download_done_rounded),
                label: Text(
                  _isExporting
                      ? 'Se generează fișierele CSV...'
                      : 'Generează CSV local (Events & Paired)',
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: isBusy ? null : _handleRestartSetup,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Pregătește o sesiune nouă'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}