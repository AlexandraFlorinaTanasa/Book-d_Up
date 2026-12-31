import 'package:flutter/foundation.dart';
import '../models/book.dart';
import '../models/experiment_models.dart';
import 'local_book_service.dart';
import 'participant_manager.dart';

enum ExperimentStep {
  firstInterface,
  firstQuestionnaire,
  secondInterface,
  secondQuestionnaire,
  readyForExport,
}

class ExperimentSessionController extends ChangeNotifier {
  ExperimentSessionController._internal();
  static final ExperimentSessionController _instance =
  ExperimentSessionController._internal();
  factory ExperimentSessionController() => _instance;

  final Stopwatch _decisionStopwatch = Stopwatch();
  final Map<ExperimentInterfaceType, Stopwatch> _taskStopwatches = {};
  final Map<ExperimentInterfaceType, int> _taskDurationMs = {};

  final List<DecisionEventRecord> _decisionEvents = [];
  final Set<String> _loggedDecisionKeys = <String>{};
  final Map<ExperimentInterfaceType, InterfaceQuestionnaireScore> _scores = {};
  final Map<ExperimentInterfaceType, String> _selectedPurchaseBookIds = {};

  String _participantId = '';
  int? _participantNumber;
  int? _counterbalanceSlot;
  ExperimentSequence _sequence = ExperimentSequence.swipeFirst;
  ExperimentStep _currentStep = ExperimentStep.firstInterface;
  String? _activeBookId;
  bool _isRecordingDecision = false;

  String get participantId => _participantId;
  int? get participantNumber => _participantNumber;
  int? get counterbalanceSlot => _counterbalanceSlot;
  ExperimentSequence get sequence => _sequence;
  ExperimentStep get currentStep => _currentStep;
  String? get activeBookId => _activeBookId;

  List<DecisionEventRecord> get decisionEvents =>
      List.unmodifiable(_decisionEvents);

  Map<ExperimentInterfaceType, InterfaceQuestionnaireScore> get scores =>
      Map.unmodifiable(_scores);

  Map<ExperimentInterfaceType, String> get selectedPurchaseBookIds =>
      Map.unmodifiable(_selectedPurchaseBookIds);

  Map<ExperimentInterfaceType, int> get taskDurationMs =>
      Map.unmodifiable(_taskDurationMs);

  String? getSelectedPurchaseBookId(ExperimentInterfaceType interfaceType) {
    return _selectedPurchaseBookIds[interfaceType];
  }

  int getTaskDurationMs(ExperimentInterfaceType interfaceType) {
    final activeStopwatch = _taskStopwatches[interfaceType];
    if (activeStopwatch != null && activeStopwatch.isRunning) {
      return activeStopwatch.elapsedMilliseconds;
    }
    return _taskDurationMs[interfaceType] ?? 0;
  }

  void startInterfaceTaskTimer(ExperimentInterfaceType interfaceType) {
    final stopwatch = _taskStopwatches.putIfAbsent(
      interfaceType,
          () => Stopwatch(),
    );
    _taskDurationMs[interfaceType] = 0;
    stopwatch
      ..reset()
      ..start();
  }

  Future<int> finishInterfaceTaskTimer(
      ExperimentInterfaceType interfaceType,
      ) async {
    final stopwatch = _taskStopwatches[interfaceType];
    if (stopwatch != null) {
      if (stopwatch.isRunning) {
        stopwatch.stop();
        final elapsed = stopwatch.elapsedMilliseconds;
        _taskDurationMs[interfaceType] = elapsed;
        stopwatch.reset();
        await ParticipantManager.setTaskDurationMs(interfaceType, elapsed);
        notifyListeners();
        return elapsed;
      }
      final cached =
          _taskDurationMs[interfaceType] ?? stopwatch.elapsedMilliseconds;
      if (cached > 0) {
        await ParticipantManager.setTaskDurationMs(interfaceType, cached);
      }
      return cached;
    }
    return _taskDurationMs[interfaceType] ?? 0;
  }

  ExperimentInterfaceType? get currentInterfaceType {
    switch (_currentStep) {
      case ExperimentStep.firstInterface:
        return _sequence == ExperimentSequence.swipeFirst
            ? ExperimentInterfaceType.swipe
            : ExperimentInterfaceType.list;
      case ExperimentStep.secondInterface:
        return _sequence == ExperimentSequence.swipeFirst
            ? ExperimentInterfaceType.list
            : ExperimentInterfaceType.swipe;
      case ExperimentStep.firstQuestionnaire:
      case ExperimentStep.secondQuestionnaire:
      case ExperimentStep.readyForExport:
        return null;
    }
  }

  ExperimentInterfaceType? get questionnaireInterfaceType {
    switch (_currentStep) {
      case ExperimentStep.firstQuestionnaire:
        return _sequence == ExperimentSequence.swipeFirst
            ? ExperimentInterfaceType.swipe
            : ExperimentInterfaceType.list;
      case ExperimentStep.secondQuestionnaire:
        return _sequence == ExperimentSequence.swipeFirst
            ? ExperimentInterfaceType.list
            : ExperimentInterfaceType.swipe;
      case ExperimentStep.firstInterface:
      case ExperimentStep.secondInterface:
      case ExperimentStep.readyForExport:
        return null;
    }
  }

  Future<void> initializeSession({bool resetStep = false}) async {
    _participantId = await ParticipantManager.getOrAssignParticipantId();
    _participantNumber = await ParticipantManager.getParticipantNumber();
    final assignment = await ParticipantManager.ensureCounterbalanceAssignment();
    _counterbalanceSlot = assignment.slotIndex;
    _sequence = await ParticipantManager.getExperimentSequence();

    _selectedPurchaseBookIds.clear();
    for (final type in ExperimentInterfaceType.values) {
      final savedBookId =
      await ParticipantManager.getSelectedPurchaseBookId(type);
      if (savedBookId != null && savedBookId.isNotEmpty) {
        _selectedPurchaseBookIds[type] = savedBookId;
      }

      final savedDuration = await ParticipantManager.getTaskDurationMs(type);
      if (savedDuration > 0 && (_taskDurationMs[type] ?? 0) == 0) {
        _taskDurationMs[type] = savedDuration;
      }
    }

    if (resetStep) {
      _currentStep = ExperimentStep.firstInterface;
    }
    notifyListeners();
  }

  Future<void> setSequence(ExperimentSequence newSequence) async {
    _sequence = newSequence;
    await ParticipantManager.setExperimentSequence(newSequence);
    notifyListeners();
  }

  Future<void> applyParticipantNumber(
      int participantNumber, {
        bool clearPurchaseSelections = false,
        bool clearTaskDurationsOnReset = false,
      }) async {
    final assignment = await ParticipantManager.applyParticipantNumber(
      participantNumber,
      clearPurchaseSelections: clearPurchaseSelections,
      clearTaskDurationsOnReset: clearTaskDurationsOnReset,
    );
    _participantNumber = participantNumber;
    _counterbalanceSlot = assignment.slotIndex;
    _sequence = assignment.sequence;
    if (clearPurchaseSelections) {
      _selectedPurchaseBookIds.clear();
    }
    if (clearTaskDurationsOnReset) {
      _taskDurationMs.clear();
    }
    notifyListeners();
  }

  Future<void> setSelectedPurchaseBook({
    required ExperimentInterfaceType interfaceType,
    required String bookId,
  }) async {
    _selectedPurchaseBookIds[interfaceType] = bookId;
    await ParticipantManager.setSelectedPurchaseBookId(interfaceType, bookId);
    notifyListeners();
  }

  void startDecisionTimer(String bookId) {
    if (currentInterfaceType == null) return;
    _activeBookId = bookId;
    _decisionStopwatch
      ..reset()
      ..start();
  }

  void stopDecisionTimer() {
    _decisionStopwatch
      ..stop()
      ..reset();
    _activeBookId = null;
  }

  Future<void> recordDecision({
    required Book book,
    required ExperimentInterfaceType interfaceType,
    required bool isMatched,
    int minValidDecisionMs = 200,
  }) async {
    if (_isRecordingDecision) return;
    if (currentInterfaceType == null || currentInterfaceType != interfaceType) {
      return;
    }

    final bool hasValidTimer =
        _activeBookId == book.stringId && _decisionStopwatch.isRunning;
    if (!hasValidTimer) {
      return;
    }

    _isRecordingDecision = true;
    try {
      _decisionStopwatch.stop();
      final int elapsedMs = _decisionStopwatch.elapsedMilliseconds;
      _decisionStopwatch.reset();
      _activeBookId = null;

      // Ignoră artefactele de tranziție/callback și tap-urile foarte rapide.
      if (elapsedMs < minValidDecisionMs) {
        if (kDebugMode) {
          debugPrint(
            '[DECISION_IGNORED] iface=${interfaceType.name} '
                'book=${book.stringId} elapsed=${elapsedMs}ms '
                'min=${minValidDecisionMs}ms',
          );
        }
        return;
      }

      final String decisionKey = '${interfaceType.name}:${book.stringId}';
      if (_loggedDecisionKeys.contains(decisionKey)) {
        return;
      }

      if (_participantId.isEmpty) {
        _participantId = await ParticipantManager.getOrAssignParticipantId();
      }

      final String primaryGenre =
      book.genres.isNotEmpty ? book.genres.first.trim() : 'Necategorizat';

      book.isMatched = isMatched;

      final record = DecisionEventRecord(
        participantId: _participantId,
        sequence: _sequence,
        interfaceType: interfaceType,
        bookId: book.stringId,
        bookTitle: book.title,
        primaryGenre: primaryGenre.isEmpty ? 'Necategorizat' : primaryGenre,
        isMatched: isMatched,
        decisionTimeMs: elapsedMs,
        timestamp: DateTime.now(),
      );

      _loggedDecisionKeys.add(decisionKey);
      _decisionEvents.add(record);

      if (kDebugMode) {
        debugPrint(
          '[DECISION_RECORDED] iface=${interfaceType.name} '
              'book=${book.stringId} matched=$isMatched elapsed=${elapsedMs}ms',
        );
      }

      await LocalBookService().markAsSwiped(book.stringId, isMatched);
      notifyListeners();
    } finally {
      _isRecordingDecision = false;
    }
  }

  void submitQuestionnaireScore(InterfaceQuestionnaireScore score) {
    stopDecisionTimer();

    _scores[score.interfaceType] = score;

    if (_currentStep == ExperimentStep.firstQuestionnaire) {
      _currentStep = ExperimentStep.secondInterface;
    } else if (_currentStep == ExperimentStep.secondQuestionnaire) {
      _currentStep = ExperimentStep.readyForExport;
    }

    notifyListeners();
  }

  Future<void> completeCurrentInterface() async {
    final activeInterface = currentInterfaceType;
    if (activeInterface != null) {
      final sw = _taskStopwatches[activeInterface];
      if (sw != null && sw.isRunning) {
        sw.stop();
        final elapsed = sw.elapsedMilliseconds;
        _taskDurationMs[activeInterface] = elapsed;
        sw.reset();
        await ParticipantManager.setTaskDurationMs(activeInterface, elapsed);
      }
    }

    stopDecisionTimer();

    if (_currentStep == ExperimentStep.firstInterface) {
      _currentStep = ExperimentStep.firstQuestionnaire;
    } else if (_currentStep == ExperimentStep.secondInterface) {
      _currentStep = ExperimentStep.secondQuestionnaire;
    }

    notifyListeners();
  }

  Future<void> resetSessionData({bool keepSequence = true}) async {
    stopDecisionTimer();
    for (final sw in _taskStopwatches.values) {
      sw
        ..stop()
        ..reset();
    }
    _taskDurationMs.clear();

    _decisionEvents.clear();
    _loggedDecisionKeys.clear();
    _scores.clear();
    _selectedPurchaseBookIds.clear();
    _currentStep = ExperimentStep.firstInterface;
    _isRecordingDecision = false;

    await ParticipantManager.clearSelectedPurchaseBookIds();
    await ParticipantManager.clearTaskDurations();

    if (!keepSequence) {
      _sequence = _sequence == ExperimentSequence.swipeFirst
          ? ExperimentSequence.listFirst
          : ExperimentSequence.swipeFirst;
      await ParticipantManager.setExperimentSequence(_sequence);
    }

    await LocalBookService().resetSessionMatches();
    notifyListeners();
  }
}
