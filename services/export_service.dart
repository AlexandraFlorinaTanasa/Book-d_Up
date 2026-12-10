import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/book.dart';
import '../models/experiment_models.dart';
import 'participant_manager.dart';

class ExportService {
  static String _escapeCsv(Object? value) {
    final safe = (value?.toString() ?? '').replaceAll('"', '""');
    return '"$safe"';
  }

  static double _meanTime(List<DecisionEventRecord> list) {
    if (list.isEmpty) return 0.0;
    final totalMs = list.fold<int>(0, (sum, item) => sum + item.decisionTimeMs);
    return totalMs / list.length;
  }

  static Book? _findBookById(List<Book> books, String? bookId) {
    if (bookId == null || bookId.trim().isEmpty) return null;
    for (final book in books) {
      if (book.stringId == bookId) return book;
    }
    return null;
  }

  static Future<void> exportStudyData({
    required List<Book> books,
    required List<DecisionEventRecord> decisionEvents,
    required Map<ExperimentInterfaceType, InterfaceQuestionnaireScore> scores,
    Map<ExperimentInterfaceType, String>? selectedPurchaseBookIds,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final participantId =
          prefs.getString(ParticipantManager.keyParticipantId) ??
              await ParticipantManager.getOrAssignParticipantId();
      final sequence = await ParticipantManager.getExperimentSequence();

      final swipePurchaseId =
          selectedPurchaseBookIds?[ExperimentInterfaceType.swipe] ??
              await ParticipantManager.getSelectedPurchaseBookId(
                ExperimentInterfaceType.swipe,
              );
      final listPurchaseId =
          selectedPurchaseBookIds?[ExperimentInterfaceType.list] ??
              await ParticipantManager.getSelectedPurchaseBookId(
                ExperimentInterfaceType.list,
              );

      final swipePurchaseBook = _findBookById(books, swipePurchaseId);
      final listPurchaseBook = _findBookById(books, listPurchaseId);

      final directory = await getTemporaryDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;

      // 1. CSV detalii per decizie
      final eventsBuffer = StringBuffer();
      eventsBuffer.writeln(
        'ParticipantID,Sequence,InterfaceType,BookID,BookTitle,PrimaryGenre,'
            'IsMatched,IsFinalPurchaseChoice,DecisionTimeMs,Timestamp',
      );
      for (final ev in decisionEvents) {
        final chosenForInterface =
        ev.interfaceType == ExperimentInterfaceType.swipe
            ? swipePurchaseId
            : listPurchaseId;
        final isFinalPurchase =
            chosenForInterface != null && ev.bookId == chosenForInterface;

        eventsBuffer.writeln([
          _escapeCsv(participantId),
          _escapeCsv(ev.sequence.name),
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
      await eventsFile.writeAsString(eventsBuffer.toString());

      // 2. CSV pereche (un rând per participant pentru t-test pereche / Wilcoxon)
      final swipeEvents = decisionEvents
          .where((e) => e.interfaceType == ExperimentInterfaceType.swipe)
          .toList();
      final listEvents = decisionEvents
          .where((e) => e.interfaceType == ExperimentInterfaceType.list)
          .toList();

      final swipeScore = scores[ExperimentInterfaceType.swipe];
      final listScore = scores[ExperimentInterfaceType.list];

      final matchedCatalogCount = books.where((b) => b.isMatched).length;
      final swipeMatchedCount = swipeEvents.where((e) => e.isMatched).length;
      final listMatchedCount = listEvents.where((e) => e.isMatched).length;

      final pairedBuffer = StringBuffer();
      pairedBuffer.writeln(
        'ParticipantID,Sequence,TotalCatalogBooks,TotalMatchedBooks,'
            'SwipeMatchedCount,ListMatchedCount,'
            'SwipePurchaseBookID,SwipePurchaseBookTitle,'
            'ListPurchaseBookID,ListPurchaseBookTitle,'
            'SwipeAvgDecisionMs,ListAvgDecisionMs,'
            'SwipeSatisfaction,ListSatisfaction,'
            'SwipeNasaTlx,ListNasaTlx,'
            'SwipeSus,ListSus',
      );
      pairedBuffer.writeln([
        _escapeCsv(participantId),
        _escapeCsv(sequence.name),
        books.length,
        matchedCatalogCount,
        swipeMatchedCount,
        listMatchedCount,
        _escapeCsv(swipePurchaseId ?? ''),
        _escapeCsv(swipePurchaseBook?.title ?? ''),
        _escapeCsv(listPurchaseId ?? ''),
        _escapeCsv(listPurchaseBook?.title ?? ''),
        _meanTime(swipeEvents).toStringAsFixed(2),
        _meanTime(listEvents).toStringAsFixed(2),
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
      await pairedFile.writeAsString(pairedBuffer.toString());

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
