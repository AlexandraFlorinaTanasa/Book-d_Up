import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/experiment_models.dart';
import '../services/experiment_session_controller.dart';
import '../services/participant_manager.dart';
import 'experiment_flow_screen.dart';

class ParticipantSetupScreen extends StatefulWidget {
  const ParticipantSetupScreen({super.key});

  @override
  State<ParticipantSetupScreen> createState() => _ParticipantSetupScreenState();
}

class _ParticipantSetupScreenState extends State<ParticipantSetupScreen> {
  static const String _keyConsentAccepted = 'study_consent_accepted';

  final ExperimentSessionController _sessionController =
  ExperimentSessionController();
  final TextEditingController _participantNumberController =
  TextEditingController();

  bool _isLoading = true;
  bool _consentAccepted = false;
  bool _isSaving = false;
  String _participantId = '';
  int? _participantNumber;
  int? _counterbalanceSlot;
  String? _numberError;
  ExperimentSequence _derivedSequence = ExperimentSequence.swipeFirst;

  @override
  void initState() {
    super.initState();
    _loadInitialState();
  }

  @override
  void dispose() {
    _participantNumberController.dispose();
    super.dispose();
  }

  int _slotForParticipantNumber(int participantNumber) {
    // Corespunde rotației modulo 4 (slot 0..3) din ParticipantManager.
    return (participantNumber - 1) % 4;
  }

  ExperimentSequence _sequenceForSlot(int slot) {
    // Slot 0, 2 -> swipeFirst; Slot 1, 3 -> listFirst.
    return (slot % 2 == 0)
        ? ExperimentSequence.swipeFirst
        : ExperimentSequence.listFirst;
  }

  String _swipeBookSetLabelForSlot(int slot) {
    // Slot 0, 1 -> Set A pe Swipe / Set B pe Listă; Slot 2, 3 -> Set B pe Swipe / Set A pe Listă.
    return (slot < 2)
        ? 'Set A pe Swipe / Set B pe Listă'
        : 'Set B pe Swipe / Set A pe Listă';
  }

  int? _parseAndValidateNumber(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _participantNumber = null;
        _counterbalanceSlot = null;
        _numberError = 'Introdu numărul participantului (1–34).';
      });
      return null;
    }

    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 1 || parsed > 34) {
      setState(() {
        _participantNumber = null;
        _counterbalanceSlot = null;
        _numberError = 'Valoarea trebuie să fie un număr întreg între 1 și 34.';
      });
      return null;
    }

    final slot = _slotForParticipantNumber(parsed);
    setState(() {
      _participantNumber = parsed;
      _counterbalanceSlot = slot;
      _derivedSequence = _sequenceForSlot(slot);
      _numberError = null;
    });
    return parsed;
  }

  Future<void> _loadInitialState() async {
    setState(() => _isLoading = true);
    try {
      await _sessionController.initializeSession();
      final prefs = await SharedPreferences.getInstance();
      final id = await ParticipantManager.getOrAssignParticipantId();
      final savedNumber = await ParticipantManager.getParticipantNumber();
      final consent = prefs.getBool(_keyConsentAccepted) ?? false;

      int? slot;
      ExperimentSequence seq = ExperimentSequence.swipeFirst;

      if (savedNumber != null && savedNumber >= 1 && savedNumber <= 34) {
        slot = _slotForParticipantNumber(savedNumber);
        seq = _sequenceForSlot(slot);
        _participantNumberController.text = savedNumber.toString();
      } else {
        final assignment =
        await ParticipantManager.ensureCounterbalanceAssignment();
        slot = assignment.slotIndex;
        seq = assignment.sequence;
      }

      if (!mounted) return;
      setState(() {
        _participantId = id;
        _participantNumber = savedNumber;
        _counterbalanceSlot = slot;
        _derivedSequence = seq;
        _consentAccepted = consent;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Eroare la încărcarea sesiunii: $e')),
      );
    }
  }

  Future<void> _startNewSession() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Inițializezi o sesiune nouă?'),
        content: const Text(
          'Această acțiune va genera un nou cod pseudonimizat și va reseta starea sesiunii curente pe dispozitiv (păstrând numărul 1–34 dacă este deja completat).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Anulează'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Inițializează'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSaving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(ParticipantManager.keyParticipantId);
      await prefs.remove(ParticipantManager.keySequence);
      await prefs.remove(ParticipantManager.keySwipeBookSet);
      await prefs.remove(ParticipantManager.keyCounterbalanceSlot);
      await prefs.setBool(_keyConsentAccepted, false);

      final newId = await ParticipantManager.getOrAssignParticipantId();
      final activeNumber =
      _parseAndValidateNumber(_participantNumberController.text);

      int? slot;
      ExperimentSequence nextSeq;

      if (activeNumber != null) {
        await _sessionController.applyParticipantNumber(
          activeNumber,
          clearPurchaseSelections: true,
        );
        slot = _slotForParticipantNumber(activeNumber);
        nextSeq = _sequenceForSlot(slot);
      } else {
        await _sessionController.resetSessionData(keepSequence: true);
        final assignment =
        await ParticipantManager.ensureCounterbalanceAssignment();
        slot = assignment.slotIndex;
        nextSeq = assignment.sequence;
      }

      await _sessionController.initializeSession(resetStep: true);

      if (!mounted) return;
      setState(() {
        _participantId = newId;
        _counterbalanceSlot = slot;
        _derivedSequence = nextSeq;
        _consentAccepted = false;
        _isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sesiune nouă inițializată pe dispozitiv.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Nu s-a putut inițializa sesiunea nouă: $e')),
      );
    }
  }

  Future<void> _confirmAndStartStudy() async {
    final number = _parseAndValidateNumber(_participantNumberController.text);
    if (!_consentAccepted || number == null || _isSaving) return;

    final slot = _slotForParticipantNumber(number);
    final derivedSequence = _sequenceForSlot(slot);

    setState(() {
      _isSaving = true;
      _counterbalanceSlot = slot;
      _derivedSequence = derivedSequence;
    });

    try {
      await _sessionController.applyParticipantNumber(
        number,
        clearPurchaseSelections: false,
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyConsentAccepted, true);

      await _sessionController.initializeSession();

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ExperimentFlowScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Eroare la pornirea experimentului: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final canStart =
        _consentAccepted && _participantNumber != null && !_isSaving;

    return Scaffold(
      appBar: AppBar(title: const Text('Configurare sesiune')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                elevation: 0,
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.55,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Identificator pseudonimizat',
                        style: textTheme.labelLarge?.copyWith(
                          color: colorScheme.onSurface.withValues(
                            alpha: 0.75,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        _participantId,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _participantNumberController,
                        enabled: !_isSaving,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(2),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Număr participant (1–34)',
                          hintText: 'Ex.: 1',
                          errorText: _numberError,
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: _parseAndValidateNumber,
                      ),
                      if (_counterbalanceSlot != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Slot modulo 4: $_counterbalanceSlot • ${_swipeBookSetLabelForSlot(_counterbalanceSlot!)}',
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _isSaving ? null : _startNewSession,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Resetează / Sesiune nouă'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Ordinea interfețelor în experiment (automată)',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.35,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _participantNumber == null
                          ? 'Ordine: — (se determină din numărul 1–34)'
                          : 'Ordine: ${_derivedSequence == ExperimentSequence.swipeFirst ? 'SwipeFirst' : 'ListFirst'}',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (_counterbalanceSlot != null &&
                        _participantNumber != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Asociere seturi: ${_swipeBookSetLabelForSlot(_counterbalanceSlot!)}',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _ConsentFormCard(
                participantId: _participantId,
                isAccepted: _consentAccepted,
                enabled: !_isSaving,
                onChanged: (val) => setState(() => _consentAccepted = val),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: canStart ? _confirmAndStartStudy : null,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Text(
                  'Confirmă și începe experimentul',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConsentFormCard extends StatelessWidget {
  final String participantId;
  final bool isAccepted;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _ConsentFormCard({
    required this.participantId,
    required this.isAccepted,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Formular de consimțământ informat',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            '• Scopul studiului: compararea a două interfețe de selecție a cărților (Card unic vs. Listă) în cadrul unei cercetări academice.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            '• Date înregistrate: identificator pseudonimizat ($participantId), secvența interfețelor, deciziile per carte, durata totală a sarcinii per interfață (ms) și scorurile chestionarelor (Satisfacție, NASA-TLX, SUS).',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            '• Confidențialitate și pseudonimizare: nu se colectează nume, e-mail, date de contact sau conturi externe; datele sunt pseudonimizate prin codul sesiunii, stocate local și exportate CSV exclusiv pentru analiză statistică.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            '• Participare voluntară: poți întrerupe participarea sau reseta sesiunea locală în orice moment.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          CheckboxListTile(
            value: isAccepted,
            onChanged: enabled ? (val) => onChanged(val ?? false) : null,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Declar că am citit informațiile și sunt de acord cu înregistrarea datelor pseudonimizate ale sesiunii pentru acest studiu.',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}
