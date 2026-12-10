import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/experiment_models.dart';

class ParticipantManager {
  static const String keyParticipantId = 'pseudonym_participant_id';
  static const String keySequence = 'experiment_sequence';
  static const String keySwipePurchaseBookId = 'experiment_swipe_purchase_book_id';
  static const String keyListPurchaseBookId = 'experiment_list_purchase_book_id';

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

  static Future<String> getOrAssignParticipantId() async {
    final prefs = await SharedPreferences.getInstance();

    final existingId = prefs.getString(keyParticipantId)?.trim();
    if (existingId != null && existingId.isNotEmpty) {
      return existingId;
    }

    final newId = _generateUniquePseudonymId();
    await prefs.setString(keyParticipantId, newId);

    if (!prefs.containsKey(keySequence)) {
      final initialSeq = _secureRandom.nextBool()
          ? ExperimentSequence.swipeFirst
          : ExperimentSequence.listFirst;
      await prefs.setString(keySequence, initialSeq.name);
    }

    return newId;
  }

  static Future<void> setExperimentSequence(ExperimentSequence sequence) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keySequence, sequence.name);
  }

  static Future<ExperimentSequence> getExperimentSequence() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(keySequence);
    return ExperimentSequence.values.firstWhere(
          (s) => s.name == saved,
      orElse: () => ExperimentSequence.swipeFirst,
    );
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
