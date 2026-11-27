enum ExperimentInterfaceType { swipe, list }

enum ExperimentSequence { swipeFirst, listFirst }

class DecisionEventRecord {
  final String participantId;
  final ExperimentSequence sequence;
  final ExperimentInterfaceType interfaceType;
  final String bookId;
  final String bookTitle;
  final String primaryGenre;
  final bool isMatched;
  final int decisionTimeMs;
  final DateTime timestamp;

  DecisionEventRecord({
    required this.participantId,
    required this.sequence,
    required this.interfaceType,
    required this.bookId,
    required this.bookTitle,
    required this.primaryGenre,
    required this.isMatched,
    required this.decisionTimeMs,
    required this.timestamp,
  });
}

class InterfaceQuestionnaireScore {
  final ExperimentInterfaceType interfaceType;
  final int choiceSatisfaction; // Scala 1 - 7
  final double rawNasaTlx; // Media celor 6 subscale (0 - 100)
  final double susScore; // Scor standardizat SUS (0 - 100)

  InterfaceQuestionnaireScore({
    required this.interfaceType,
    required this.choiceSatisfaction,
    required this.rawNasaTlx,
    required this.susScore,
  });
}