enum ExperimentInterfaceMode { swipe, list }

class DecisionRecord {
  final String participantId;
  final ExperimentInterfaceMode interfaceMode;
  final String bookId;
  final String bookTitle;
  final bool isMatch;
  final int decisionTimeMs;
  final DateTime timestamp;

  DecisionRecord({
    required this.participantId,
    required this.interfaceMode,
    required this.bookId,
    required this.bookTitle,
    required this.isMatch,
    required this.decisionTimeMs,
    required this.timestamp,
  });

  DecisionRecord copyWith({
    String? participantId,
    ExperimentInterfaceMode? interfaceMode,
    String? bookId,
    String? bookTitle,
    bool? isMatch,
    int? decisionTimeMs,
    DateTime? timestamp,
  }) {
    return DecisionRecord(
      participantId: participantId ?? this.participantId,
      interfaceMode: interfaceMode ?? this.interfaceMode,
      bookId: bookId ?? this.bookId,
      bookTitle: bookTitle ?? this.bookTitle,
      isMatch: isMatch ?? this.isMatch,
      decisionTimeMs: decisionTimeMs ?? this.decisionTimeMs,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}

class LocalDecisionLogger {
  LocalDecisionLogger._();
  static final LocalDecisionLogger instance = LocalDecisionLogger._();

  final List<DecisionRecord> _records = [];

  List<DecisionRecord> get records => List.unmodifiable(_records);

  void logDecision({
    required String participantId,
    required ExperimentInterfaceMode interfaceMode,
    required String bookId,
    required String bookTitle,
    required bool isMatch,
    required int decisionTimeMs,
    DateTime? timestamp,
  }) {
    final safeTimeMs = decisionTimeMs < 0 ? 0 : decisionTimeMs;

    _records.add(
      DecisionRecord(
        participantId: participantId.trim(),
        interfaceMode: interfaceMode,
        bookId: bookId.trim(),
        bookTitle: bookTitle.trim(),
        isMatch: isMatch,
        decisionTimeMs: safeTimeMs,
        timestamp: timestamp ?? DateTime.now(),
      ),
    );
  }

  List<DecisionRecord> recordsForMode(ExperimentInterfaceMode mode) {
    return _records.where((r) => r.interfaceMode == mode).toList();
  }

  void clear() => _records.clear();
}