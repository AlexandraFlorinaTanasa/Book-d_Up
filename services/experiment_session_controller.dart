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
  final Map<ExperimentInterfaceType, InterfaceQuestionnaireScore> _scores = {};
  final Map<ExperimentInterfaceType, String> _selectedPurchaseBookIds = {};

  String _participantId = '';
  ExperimentSequence _sequence = ExperimentSequence.swipeFirst;
  ExperimentStep _currentStep = ExperimentStep.firstInterface;
  String? _activeBookId;

  String get participantId => _participantId;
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

  /// Returnează ID-ul cărții alese final pentru cumpărare într-o anumită interfață.
  String? getSelectedPurchaseBookId(ExperimentInterfaceType interfaceType) {
    return _selectedPurchaseBookIds[interfaceType];
  }

  /// Returnează timpul total al sarcinii (ms) pentru o interfață.
  /// Dacă cronometrul este încă pornit, întoarce durata acumulată până în prezent.
  int getTaskDurationMs(ExperimentInterfaceType interfaceType) {
    final activeStopwatch = _taskStopwatches[interfaceType];
    if (activeStopwatch != null && activeStopwatch.isRunning) {
      return activeStopwatch.elapsedMilliseconds;
    }
    return _taskDurationMs[interfaceType] ?? 0;
  }

  /// Pornește cronometrul total al sarcinii pentru o interfață (de la afișarea setului).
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

  /// Oprește și persistă în memorie timpul total al sarcinii (ms) pentru o interfață.
  int finishInterfaceTaskTimer(ExperimentInterfaceType interfaceType) {
    final stopwatch = _taskStopwatches[interfaceType];
    if (stopwatch != null) {
      stopwatch.stop();
      final elapsed = stopwatch.elapsedMilliseconds;
      _taskDurationMs[interfaceType] = elapsed;
      stopwatch.reset();
      notifyListeners();
      return elapsed;
    }
    return _taskDurationMs[interfaceType] ?? 0;
  }

  /// Interfața activă în pasul curent al secvenței (sau null în afara ecranelor de interfață).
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

  /// Interfața care urmează să fie evaluată în chestionarul curent.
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
    _sequence = await ParticipantManager.getExperimentSequence();

    _selectedPurchaseBookIds.clear();
    for (final type in ExperimentInterfaceType.values) {
      final savedBookId =
      await ParticipantManager.getSelectedPurchaseBookId(type);
      if (savedBookId != null && savedBookId.isNotEmpty) {
        _selectedPurchaseBookIds[type] = savedBookId;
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

  /// Salvează cartea aleasă final pentru cumpărare în interfața curentă.
  Future<void> setSelectedPurchaseBook({
    required ExperimentInterfaceType interfaceType,
    required String bookId,
  }) async {
    _selectedPurchaseBookIds[interfaceType] = bookId;
    await ParticipantManager.setSelectedPurchaseBookId(interfaceType, bookId);
    notifyListeners();
  }

  /// Pornește sau resetează cronometrul exact în momentul în care o carte devine vizibilă.
  void startDecisionTimer(String bookId) {
    _activeBookId = bookId;
    _decisionStopwatch
      ..reset()
      ..start();
  }

  /// Oprește cronometrul, înregistrează decizia și actualizează starea locală a cărții.
  Future<void> recordDecision({
    required Book book,
    required ExperimentInterfaceType interfaceType,
    required bool isMatched,
  }) async {
    _decisionStopwatch.stop();
    final int elapsedMs = _activeBookId == book.stringId
        ? _decisionStopwatch.elapsedMilliseconds
        : 0;
    _decisionStopwatch.reset();
    _activeBookId = null;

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

    _decisionEvents.add(record);
    await LocalBookService().markAsSwiped(book.stringId, isMatched);
    notifyListeners();
  }

  /// Salvează scorurile NASA-TLX, SUS și satisfacția pentru o interfață și avansează pasul.
  void submitQuestionnaireScore(InterfaceQuestionnaireScore score) {
    _decisionStopwatch
      ..stop()
      ..reset();
    _activeBookId = null;

    _scores[score.interfaceType] = score;

    if (_currentStep == ExperimentStep.firstQuestionnaire) {
      _currentStep = ExperimentStep.secondInterface;
    } else if (_currentStep == ExperimentStep.secondQuestionnaire) {
      _currentStep = ExperimentStep.readyForExport;
    }

    notifyListeners();
  }

  /// Trece de la interfața curentă la chestionarul corespunzător.
  void completeCurrentInterface() {
    _decisionStopwatch
      ..stop()
      ..reset();
    _activeBookId = null;

    if (_currentStep == ExperimentStep.firstInterface) {
      _currentStep = ExperimentStep.firstQuestionnaire;
    } else if (_currentStep == ExperimentStep.secondInterface) {
      _currentStep = ExperimentStep.secondQuestionnaire;
    }

    notifyListeners();
  }

  /// Resetează datele din sesiunea curentă și match-urile locale pentru un nou test.
  Future<void> resetSessionData({bool keepSequence = true}) async {
    _decisionStopwatch
      ..stop()
      ..reset();
    for (final sw in _taskStopwatches.values) {
      sw
        ..stop()
        ..reset();
    }
    _taskDurationMs.clear();

    _activeBookId = null;
    _decisionEvents.clear();
    _scores.clear();
    _selectedPurchaseBookIds.clear();
    _currentStep = ExperimentStep.firstInterface;

    await ParticipantManager.clearSelectedPurchaseBookIds();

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
