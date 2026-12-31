import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/book.dart';
import '../models/experiment_models.dart';
import 'experiment_session_controller.dart';
import 'participant_manager.dart';

class ExportService {
  static const int minValidDecisionMs = 150;

  static String _escapeCsv(Object? value) {
    final safe = (value?.toString() ?? '').replaceAll('"', '""');
    return '"$safe"';
  }

  static Future<void> _writeCsvWithBom(File file, String content) async {
    final bytes = utf8.encode('\uFEFF$content');
    await file.writeAsBytes(bytes, flush: true);
  }

  /// Deduplică defensiv evenimentele per (interfață, carte), păstrând ultima decizie.
  static List<DecisionEventRecord> _deduplicateEvents(
      List<DecisionEventRecord> events,
      ) {
    final Map<String, DecisionEventRecord> byKey = {};
    for (final ev in events) {
      final key = '${ev.interfaceType.name}:${ev.bookId}';
      byKey[key] = ev;
    }
    return byKey.values.toList();
  }

  static double _meanValidTime(List<DecisionEventRecord> list) {
    final valid =
    list.where((item) => item.decisionTimeMs >= minValidDecisionMs).toList();
    if (valid.isEmpty) return 0.0;
    final totalMs =
    valid.fold<int>(0, (sum, item) => sum + item.decisionTimeMs);
    return totalMs / valid.length;
  }

  static String _resolveBookTitle({
    required List<Book> books,
    required List<DecisionEventRecord> decisionEvents,
    required String? bookId,
  }) {
    final cleanId = (bookId ?? '').trim();
    if (cleanId.isEmpty) return '';

    for (final book in books) {
      if (book.stringId == cleanId) {
        return book.title;
      }
    }

    for (final ev in decisionEvents) {
      if (ev.bookId == cleanId && ev.bookTitle.trim().isNotEmpty) {
        return ev.bookTitle;
      }
    }

    return '';
  }

  static Future<int> _resolveTaskDurationMs({
    required ExperimentInterfaceType interfaceType,
    required ExperimentSessionController sessionController,
    Map<ExperimentInterfaceType, int>? taskDurationMs,
  }) async {
    final explicit = taskDurationMs?[interfaceType];
    if (explicit != null && explicit > 0) {
      return explicit;
    }

    final fromController = sessionController.getTaskDurationMs(interfaceType);
    if (fromController > 0) {
      return fromController;
    }

    final fromPrefs = await ParticipantManager.getTaskDurationMs(interfaceType);
    if (fromPrefs > 0) {
      return fromPrefs;
    }

    return explicit ?? fromController;
  }

  static Future<void> exportStudyData({
    required List<Book> books,
    required List<DecisionEventRecord> decisionEvents,
    required Map<ExperimentInterfaceType, InterfaceQuestionnaireScore> scores,
    Map<ExperimentInterfaceType, String>? selectedPurchaseBookIds,
    Map<ExperimentInterfaceType, int>? taskDurationMs,
  }) async {
    try {
      final cleanEvents = _deduplicateEvents(decisionEvents);

      final prefs = await SharedPreferences.getInstance();
      final participantId =
          prefs.getString(ParticipantManager.keyParticipantId) ??
              await ParticipantManager.getOrAssignParticipantId();
      final participantNumber = await ParticipantManager.getParticipantNumber();
      final sequence = await ParticipantManager.getExperimentSequence();
      final counterbalanceSlot =
      await ParticipantManager.getCounterbalanceSlot();
      final swipeBookSet = await ParticipantManager.getSwipeBookSet();
      final listBookSet = await ParticipantManager.getListBookSet();
      final sessionController = ExperimentSessionController();

      final rawSwipePurchaseId =
          selectedPurchaseBookIds?[ExperimentInterfaceType.swipe] ??
              await ParticipantManager.getSelectedPurchaseBookId(
                ExperimentInterfaceType.swipe,
              );
      final rawListPurchaseId =
          selectedPurchaseBookIds?[ExperimentInterfaceType.list] ??
              await ParticipantManager.getSelectedPurchaseBookId(
                ExperimentInterfaceType.list,
              );

      final swipePurchaseId =
      (rawSwipePurchaseId != null && rawSwipePurchaseId.trim().isNotEmpty)
          ? rawSwipePurchaseId.trim()
          : null;
      final listPurchaseId =
      (rawListPurchaseId != null && rawListPurchaseId.trim().isNotEmpty)
          ? rawListPurchaseId.trim()
          : null;

      final swipePurchaseTitle = _resolveBookTitle(
        books: books,
        decisionEvents: cleanEvents,
        bookId: swipePurchaseId,
      );
      final listPurchaseTitle = _resolveBookTitle(
        books: books,
        decisionEvents: cleanEvents,
        bookId: listPurchaseId,
      );

      final int swipeTaskDurationMs = await _resolveTaskDurationMs(
        interfaceType: ExperimentInterfaceType.swipe,
        sessionController: sessionController,
        taskDurationMs: taskDurationMs,
      );
      final int listTaskDurationMs = await _resolveTaskDurationMs(
        interfaceType: ExperimentInterfaceType.list,
        sessionController: sessionController,
        taskDurationMs: taskDurationMs,
      );

      final directory = await getTemporaryDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;

      // 1. CSV detalii per decizie
      final eventsBuffer = StringBuffer();
      eventsBuffer.writeln(
        'ParticipantID,ParticipantNumber,Sequence,CounterbalanceSlot,BookSet,'
            'InterfaceType,BookID,BookTitle,PrimaryGenre,'
            'IsMatched,IsFinalPurchaseChoice,DecisionTimeMs,Timestamp',
      );
      for (final ev in cleanEvents) {
        final chosenForInterface =
        ev.interfaceType == ExperimentInterfaceType.swipe
            ? swipePurchaseId
            : listPurchaseId;
        final isFinalPurchase =
            chosenForInterface != null && ev.bookId == chosenForInterface;
        final assignedBookSet =
        ev.interfaceType == ExperimentInterfaceType.swipe
            ? swipeBookSet
            : listBookSet;

        eventsBuffer.writeln([
          _escapeCsv(participantId),
          participantNumber?.toString() ?? '',
          _escapeCsv(ev.sequence.name),
          counterbalanceSlot,
          _escapeCsv(assignedBookSet.name),
          _escapeCsv(ev.interfaceType.name),
          _escapeCsv(ev.bookId),
          _escapeCsv(ev.bookTitle),
          _escapeCsv(ev.primaryGenre),
          ev.isMatched ? 1 : 0,
          isFinalPurchase ? 1 : 0,
          ev.decisionTimeMs,
          _escapeCsv(ev.timestamp.toIso8601String()),
        ].join(','));
      }

      final eventsPath =
          '${directory.path}/bookdup_events_${participantId}_$stamp.csv';
      final eventsFile = File(eventsPath);
      await _writeCsvWithBom(eventsFile, eventsBuffer.toString());

      // 2. CSV pereche (un rând per participant pentru t-test pereche / Wilcoxon)
      final swipeEvents = cleanEvents
          .where((e) => e.interfaceType == ExperimentInterfaceType.swipe)
          .toList();
      final listEvents = cleanEvents
          .where((e) => e.interfaceType == ExperimentInterfaceType.list)
          .toList();

      final swipeScore = scores[ExperimentInterfaceType.swipe];
      final listScore = scores[ExperimentInterfaceType.list];

      final swipeMatchedCount = swipeEvents.where((e) => e.isMatched).length;
      final listMatchedCount = listEvents.where((e) => e.isMatched).length;
      final totalMatchedFromEvents = swipeMatchedCount + listMatchedCount;

      final pairedBuffer = StringBuffer();
      pairedBuffer.writeln(
        'ParticipantID,ParticipantNumber,Sequence,CounterbalanceSlot,'
            'SwipeBookSet,ListBookSet,'
            'TotalCatalogBooks,TotalMatchedBooks,'
            'SwipeMatchedCount,ListMatchedCount,'
            'SwipeEventsCount,ListEventsCount,'
            'SwipePurchaseBookID,SwipePurchaseBookTitle,'
            'ListPurchaseBookID,ListPurchaseBookTitle,'
            'SwipeTaskDurationMs,ListTaskDurationMs,'
            'SwipeAvgDecisionMs,ListAvgDecisionMs,'
            'SwipeSatisfaction,ListSatisfaction,'
            'SwipeNasaTlx,ListNasaTlx,'
            'SwipeSus,ListSus',
      );
      pairedBuffer.writeln([
        _escapeCsv(participantId),
        participantNumber?.toString() ?? '',
        _escapeCsv(sequence.name),
        counterbalanceSlot,
        _escapeCsv(swipeBookSet.name),
        _escapeCsv(listBookSet.name),
        books.length,
        totalMatchedFromEvents,
        swipeMatchedCount,
        listMatchedCount,
        swipeEvents.length,
        listEvents.length,
        _escapeCsv(swipePurchaseId ?? ''),
        _escapeCsv(swipePurchaseTitle),
        _escapeCsv(listPurchaseId ?? ''),
        _escapeCsv(listPurchaseTitle),
        swipeTaskDurationMs,
        listTaskDurationMs,
        _meanValidTime(swipeEvents).toStringAsFixed(2),
        _meanValidTime(listEvents).toStringAsFixed(2),
        swipeScore?.choiceSatisfaction ?? '',
        listScore?.choiceSatisfaction ?? '',
        swipeScore?.rawNasaTlx.toStringAsFixed(2) ?? '',
        listScore?.rawNasaTlx.toStringAsFixed(2) ?? '',
        swipeScore?.susScore.toStringAsFixed(2) ?? '',
        listScore?.susScore.toStringAsFixed(2) ?? '',
      ].join(','));

      final pairedPath =
          '${directory.path}/bookdup_paired_${participantId}_$stamp.csv';
      final pairedFile = File(pairedPath);
      await _writeCsvWithBom(pairedFile, pairedBuffer.toString());

      await Share.shareXFiles(
        [XFile(eventsPath), XFile(pairedPath)],
        text: 'Date experiment disertație - Participant: $participantId',
      );
    } catch (e) {
      debugPrint('Eroare la exportul datelor: $e');
      rethrow;
    }
  }
}
