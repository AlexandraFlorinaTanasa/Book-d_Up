import 'package:flutter/material.dart';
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

  bool _isLoading = true;
  bool _consentAccepted = false;
  bool _isSaving = false;
  String _participantId = '';
  ExperimentSequence _selectedSequence = ExperimentSequence.swipeFirst;

  @override
  void initState() {
    super.initState();
    _loadInitialState();
  }

  Future<void> _loadInitialState() async {
    setState(() => _isLoading = true);
    try {
      await _sessionController.initializeSession();
      final prefs = await SharedPreferences.getInstance();
      final id = await ParticipantManager.getOrAssignParticipantId();
      final seq = await ParticipantManager.getExperimentSequence();
      final consent = prefs.getBool(_keyConsentAccepted) ?? false;

      if (!mounted) return;
      setState(() {
        _participantId = id;
        _selectedSequence = seq;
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

  Future<void> _onSequenceChanged(ExperimentSequence? value) async {
    if (value == null || _isSaving) return;
    setState(() => _selectedSequence = value);
    await _sessionController.setSequence(value);
  }

  Future<void> _startNewSession() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Inițializezi o sesiune nouă?'),
        content: const Text(
          'Această acțiune va genera un nou cod de participant și va reseta starea sesiunii curente pe dispozitiv.',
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
      await prefs.setBool(_keyConsentAccepted, false);

      final newId = await ParticipantManager.getOrAssignParticipantId();
      final newSeq = await ParticipantManager.getExperimentSequence();

      await _sessionController.resetSessionData(keepSequence: true);
      await _sessionController.setSequence(newSeq);
      await _sessionController.initializeSession();

      if (!mounted) return;
      setState(() {
        _participantId = newId;
        _selectedSequence = newSeq;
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
    if (!_consentAccepted || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      await _sessionController.setSequence(_selectedSequence);
      await _sessionController.initializeSession();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyConsentAccepted, true);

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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Configurare sesiune'),
      ),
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
                      const SizedBox(height: 8),
                      Text(
                        'Codul leagă interacțiunile și chestionarele aceleiași sesiuni pentru analiza pereche, fără a colecta date de identificare directă.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(
                            alpha: 0.75,
                          ),
                        ),
                      ),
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
                'Ordinea interfețelor în experiment',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              RadioGroup<ExperimentSequence>(
                groupValue: _selectedSequence,
                onChanged: (ExperimentSequence? value) {
                  if (_isSaving || value == null) return;
                  _onSequenceChanged(value);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RadioListTile<ExperimentSequence>(
                      value: ExperimentSequence.swipeFirst,
                      enabled: !_isSaving,
                      title: const Text('SwipeFirst'),
                      contentPadding: EdgeInsets.zero,
                    ),
                    RadioListTile<ExperimentSequence>(
                      value: ExperimentSequence.listFirst,
                      enabled: !_isSaving,
                      title: const Text('ListFirst'),
                      contentPadding: EdgeInsets.zero,
                    ),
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
                onPressed: (_consentAccepted && !_isSaving)
                    ? _confirmAndStartStudy
                    : null,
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
            '• Date înregistrate: identificator pseudonimizat ($participantId), secvența interfețelor, deciziile per carte, timpul de decizie (ms) și scorurile chestionarelor (Satisfacție, NASA-TLX, SUS).',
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
