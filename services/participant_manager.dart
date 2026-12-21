import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/experiment_models.dart';

enum ExperimentalBookSet { setA, setB }

class CounterbalanceAssignment {
  final int slotIndex; // 0..3
  final ExperimentSequence sequence;
  final ExperimentalBookSet swipeSet;

  const CounterbalanceAssignment({
    required this.slotIndex,
    required this.sequence,
    required this.swipeSet,
  });

  ExperimentalBookSet get listSet => swipeSet == ExperimentalBookSet.setA
      ? ExperimentalBookSet.setB
      : ExperimentalBookSet.setA;
}

class ParticipantManager {
  static const String keyParticipantId = 'pseudonym_participant_id';
  static const String keySequence = 'experiment_sequence';
  static const String keySwipePurchaseBookId = 'experiment_swipe_purchase_book_id';
  static const String keyListPurchaseBookId = 'experiment_list_purchase_book_id';

  // Contrabalansare deterministă (rotație modulo 4)
  static const String keyGlobalParticipantCounter =
      'experiment_global_participant_counter';
  static const String keyCounterbalanceSlot = 'experiment_counterbalance_slot';
  static const String keySwipeBookSet = 'experiment_swipe_book_set';

  static final Random _secureRandom = Random.secure();

  static String _generateUniquePseudonymId() {
    final timePart = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final randPart = List.generate(
      6,
          (_) => _secureRandom.nextInt(36),
    ).map((n) => n.toRadixString(36)).join();
    return 'pt_${timePart}_$randPart';
  }

  static String _purchaseKeyFor(ExperimentInterfaceType interfaceType) {
    return interfaceType == ExperimentInterfaceType.swipe
        ? keySwipePurchaseBookId
        : keyListPurchaseBookId;
  }

  static CounterbalanceAssignment _assignmentForSlot(int slotIndex) {
    final normalizedSlot = ((slotIndex % 4) + 4) % 4;
    switch (normalizedSlot) {
      case 0:
        return const CounterbalanceAssignment(
          slotIndex: 0,
          sequence: ExperimentSequence.swipeFirst,
          swipeSet: ExperimentalBookSet.setA,
        );
      case 1:
        return const CounterbalanceAssignment(
          slotIndex: 1,
          sequence: ExperimentSequence.listFirst,
          swipeSet: ExperimentalBookSet.setA,
        );
      case 2:
        return const CounterbalanceAssignment(
          slotIndex: 2,
          sequence: ExperimentSequence.swipeFirst,
          swipeSet: ExperimentalBookSet.setB,
        );
      case 3:
      default:
        return const CounterbalanceAssignment(
          slotIndex: 3,
          sequence: ExperimentSequence.listFirst,
          swipeSet: ExperimentalBookSet.setB,
        );
    }
  }

  static Future<CounterbalanceAssignment> _persistSlotAssignment(
      SharedPreferences prefs,
      int slotIndex,
      ) async {
    final assignment = _assignmentForSlot(slotIndex);
    await prefs.setInt(keyCounterbalanceSlot, assignment.slotIndex);
    await prefs.setString(keySequence, assignment.sequence.name);
    await prefs.setString(keySwipeBookSet, assignment.swipeSet.name);
    return assignment;
  }

  static Future<String> getOrAssignParticipantId() async {
    final prefs = await SharedPreferences.getInstance();

    final existingId = prefs.getString(keyParticipantId)?.trim();
    if (existingId != null && existingId.isNotEmpty) {
      await ensureCounterbalanceAssignment();
      return existingId;
    }

    final newId = _generateUniquePseudonymId();
    await prefs.setString(keyParticipantId, newId);

    final nextCounter = (prefs.getInt(keyGlobalParticipantCounter) ?? 0);
    await _persistSlotAssignment(prefs, nextCounter);
    await prefs.setInt(keyGlobalParticipantCounter, nextCounter + 1);

    return newId;
  }

  /// Alocă un ID pseudonim nou și avansează rotația modulo 4 pentru următorul participant.
  static Future<String> assignNewParticipantForNextSlot() async {
    final prefs = await SharedPreferences.getInstance();
    final newId = _generateUniquePseudonymId();
    await prefs.setString(keyParticipantId, newId);

    final nextCounter = (prefs.getInt(keyGlobalParticipantCounter) ?? 0);
    await _persistSlotAssignment(prefs, nextCounter);
    await prefs.setInt(keyGlobalParticipantCounter, nextCounter + 1);

    await clearSelectedPurchaseBookIds();
    return newId;
  }

  static Future<CounterbalanceAssignment> ensureCounterbalanceAssignment() async {
    final prefs = await SharedPreferences.getInstance();
    final savedSlot = prefs.getInt(keyCounterbalanceSlot);
    if (savedSlot != null) {
      final assignment = _assignmentForSlot(savedSlot);
      if (!prefs.containsKey(keySequence)) {
        await prefs.setString(keySequence, assignment.sequence.name);
      }
      if (!prefs.containsKey(keySwipeBookSet)) {
        await prefs.setString(keySwipeBookSet, assignment.swipeSet.name);
      }
      return assignment;
    }

    final nextCounter = (prefs.getInt(keyGlobalParticipantCounter) ?? 0);
    final assignment = await _persistSlotAssignment(prefs, nextCounter);
    await prefs.setInt(keyGlobalParticipantCounter, nextCounter + 1);
    return assignment;
  }

  static Future<int> getCounterbalanceSlot() async {
    final assignment = await ensureCounterbalanceAssignment();
    return assignment.slotIndex;
  }

  static Future<ExperimentalBookSet> getSwipeBookSet() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(keySwipeBookSet);
    if (saved != null) {
      return ExperimentalBookSet.values.firstWhere(
            (s) => s.name == saved,
        orElse: () => ExperimentalBookSet.setA,
      );
    }
    final assignment = await ensureCounterbalanceAssignment();
    return assignment.swipeSet;
  }

  static Future<ExperimentalBookSet> getListBookSet() async {
    final swipeSet = await getSwipeBookSet();
    return swipeSet == ExperimentalBookSet.setA
        ? ExperimentalBookSet.setB
        : ExperimentalBookSet.setA;
  }

  static Future<void> setExperimentSequence(ExperimentSequence sequence) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keySequence, sequence.name);
  }

  static Future<ExperimentSequence> getExperimentSequence() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(keySequence);
    if (saved != null) {
      return ExperimentSequence.values.firstWhere(
            (s) => s.name == saved,
        orElse: () => ExperimentSequence.swipeFirst,
      );
    }
    final assignment = await ensureCounterbalanceAssignment();
    return assignment.sequence;
  }

  static Future<void> setSelectedPurchaseBookId(
      ExperimentInterfaceType interfaceType,
      String bookId,
      ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_purchaseKeyFor(interfaceType), bookId);
  }

  static Future<String?> getSelectedPurchaseBookId(
      ExperimentInterfaceType interfaceType,
      ) async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_purchaseKeyFor(interfaceType))?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  static Future<void> clearSelectedPurchaseBookIds() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keySwipePurchaseBookId);
    await prefs.remove(keyListPurchaseBookId);
  }
}
