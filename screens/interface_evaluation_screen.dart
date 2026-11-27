import 'package:flutter/material.dart';
import '../models/experiment_models.dart';
import '../services/experiment_session_controller.dart';

class InterfaceEvaluationScreen extends StatefulWidget {
  final ExperimentInterfaceType interfaceType;
  final void Function(InterfaceQuestionnaireScore score)? onSubmitted;

  const InterfaceEvaluationScreen({
    super.key,
    required this.interfaceType,
    this.onSubmitted,
  });

  @override
  State<InterfaceEvaluationScreen> createState() =>
      _InterfaceEvaluationScreenState();
}

class _InterfaceEvaluationScreenState extends State<InterfaceEvaluationScreen> {
  final ExperimentSessionController _sessionController =
  ExperimentSessionController();

  bool _isSubmitting = false;

  // 1. Satisfacția față de alegere (Likert 1 - 7)
  int _choiceSatisfaction = 4;

  // 2. NASA-TLX (6 subscale pe scala 0 - 100)
  double _mentalDemand = 50;
  double _physicalDemand = 50;
  double _temporalDemand = 50;
  double _performance = 50; // 0 = performanță bună / reușită, 100 = eșec / slabă
  double _effort = 50;
  double _frustration = 50;

  // 3. SUS (10 itemi standardizați pe scala 1 - 5; implicit 3 = neutru)
  final List<int> _susAnswers = List<int>.filled(10, 3);

  static const List<String> _susItems = [
    '1. Cred că aș dori să folosesc această interfață frecvent.',
    '2. Am considerat interfața inutil de complexă.',
    '3. Am considerat că interfața este ușor de utilizat.',
    '4. Cred că aș avea nevoie de suport tehnic pentru a putea folosi această interfață.',
    '5. Am considerat că diferitele funcții ale acestei interfețe sunt bine integrate.',
    '6. Am considerat că există prea multă inconsecvență în această interfață.',
    '7. Îmi imaginez că majoritatea oamenilor ar învăța să folosească această interfață foarte repede.',
    '8. Am considerat că interfața este foarte greoaie / incomodă de utilizat.',
    '9. M-am simțit foarte încrezător folosind această interfață.',
    '10. A trebuit să învăț o mulțime de lucruri înainte să mă pot descurca cu această interfață.',
  ];

  double _calculateRawNasaTlx() {
    final sum = _mentalDemand +
        _physicalDemand +
        _temporalDemand +
        _performance +
        _effort +
        _frustration;
    return sum / 6.0;
  }

  double _calculateSusScore() {
    double adjustedSum = 0;
    for (int i = 0; i < _susAnswers.length; i++) {
      final int value = _susAnswers[i];
      final bool isOddItem = (i + 1).isOdd; // 1, 3, 5, 7, 9
      adjustedSum += isOddItem ? (value - 1) : (5 - value);
    }
    return adjustedSum * 2.5;
  }

  void _submitEvaluation() {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final score = InterfaceQuestionnaireScore(
      interfaceType: widget.interfaceType,
      choiceSatisfaction: _choiceSatisfaction,
      rawNasaTlx: _calculateRawNasaTlx(),
      susScore: _calculateSusScore(),
    );

    _sessionController.submitQuestionnaireScore(score);
    widget.onSubmitted?.call(score);
  }

  String _interfaceTitle() {
    return widget.interfaceType == ExperimentInterfaceType.swipe
        ? 'Card unic (Swipe)'
        : 'Listă comparativă (Listă)';
  }

  Widget _buildSectionCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildNasaSlider({
    required BuildContext context,
    required String label,
    required String lowLabel,
    required String highLabel,
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                value.round().toString(),
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Slider(
            value: value,
            min: 0,
            max: 100,
            divisions: 100,
            label: value.round().toString(),
            onChanged: onChanged,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                lowLabel,
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              Text(
                highLabel,
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSusQuestionTile(BuildContext context, int index) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final currentVal = _susAnswers[index];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _susItems[index],
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(5, (idx) {
              final int rating = idx + 1;
              final bool selected = currentVal == rating;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: idx < 4 ? 6 : 0),
                  child: ChoiceChip(
                    label: Center(child: Text('$rating')),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _susAnswers[index] = rating);
                    },
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '1 = Dezacord total',
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
              Text(
                '5 = Acord total',
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text('Evaluare: ${_interfaceTitle()}'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSectionCard(
                context: context,
                title: '1. Satisfacția față de alegere',
                subtitle:
                'Cât de mulțumit ești de cărțile selectate / deciziile luate folosind această interfață? (1 = Foarte nemulțumit, 7 = Foarte mulțumit)',
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(7, (idx) {
                        final int score = idx + 1;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(right: idx < 6 ? 4 : 0),
                            child: ChoiceChip(
                              label: Center(child: Text('$score')),
                              selected: _choiceSatisfaction == score,
                              onSelected: (_) {
                                setState(() => _choiceSatisfaction = score);
                              },
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '1 - Deloc mulțumit',
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                        Text(
                          '7 - Foarte mulțumit',
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildSectionCard(
                context: context,
                title: '2. Încărcarea cognitivă (NASA-TLX)',
                subtitle:
                'Evaluează fiecare dimensiune pe scala 0–100 pentru interfața tocmai testată.',
                child: Column(
                  children: [
                    _buildNasaSlider(
                      context: context,
                      label: 'Solicitare mentală (Mental Demand)',
                      lowLabel: '0 - Foarte redusă',
                      highLabel: '100 - Foarte ridicată',
                      value: _mentalDemand,
                      onChanged: (v) => setState(() => _mentalDemand = v),
                    ),
                    _buildNasaSlider(
                      context: context,
                      label: 'Solicitare fizică (Physical Demand)',
                      lowLabel: '0 - Foarte redusă',
                      highLabel: '100 - Foarte ridicată',
                      value: _physicalDemand,
                      onChanged: (v) => setState(() => _physicalDemand = v),
                    ),
                    _buildNasaSlider(
                      context: context,
                      label: 'Solicitare temporală / ritm (Temporal Demand)',
                      lowLabel: '0 - Deloc presant',
                      highLabel: '100 - Foarte presant',
                      value: _temporalDemand,
                      onChanged: (v) => setState(() => _temporalDemand = v),
                    ),
                    _buildNasaSlider(
                      context: context,
                      label: 'Performanță percepută (Performance)',
                      lowLabel: '0 - Reușită / Bună',
                      highLabel: '100 - Slabă / Eșec',
                      value: _performance,
                      onChanged: (v) => setState(() => _performance = v),
                    ),
                    _buildNasaSlider(
                      context: context,
                      label: 'Efort depus (Effort)',
                      lowLabel: '0 - Minim',
                      highLabel: '100 - Maxim',
                      value: _effort,
                      onChanged: (v) => setState(() => _effort = v),
                    ),
                    _buildNasaSlider(
                      context: context,
                      label: 'Frustrare / disconfort (Frustration)',
                      lowLabel: '0 - Deloc frustrat',
                      highLabel: '100 - Foarte frustrat',
                      value: _frustration,
                      onChanged: (v) => setState(() => _frustration = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildSectionCard(
                context: context,
                title: '3. Uzabilitate percepută (SUS)',
                subtitle:
                'Indică gradul tău de acord pentru fiecare afirmație (1 = Dezacord total, 5 = Acord total).',
                child: Column(
                  children: List.generate(
                    _susItems.length,
                        (index) => _buildSusQuestionTile(context, index),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _isSubmitting ? null : _submitEvaluation,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Salvează evaluarea și continuă',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}