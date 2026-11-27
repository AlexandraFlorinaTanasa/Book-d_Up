import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/experiment_models.dart';

class ParticipantManager {
  static const String keyParticipantId = 'pseudonym_participant_id';
  static const String keySequence = 'experiment_sequence';

  static final Random _secureRandom = Random.secure();

  static String _generateUniquePseudonymId() {
    final timePart = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final randPart = List.generate(
      6,
          (_) => _secureRandom.nextInt(36),
    ).map((n) => n.toRadixString(36)).join();
    return 'pt_${timePart}_$randPart';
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
}