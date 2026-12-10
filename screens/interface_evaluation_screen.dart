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

  // 1. Satisfacția față de alegere (Likert 1 - 7; null = neselectat)
  int? _choiceSatisfaction;

  // 2. NASA-TLX (6 subscale pe scala 0 - 100; null = neselectat)
  double? _mentalDemand;
  double? _physicalDemand;
  double? _temporalDemand;
  double? _performance; // 0 = performanță bună / reușită, 100 = eșec / slabă
  double? _effort;
  double? _frustration;

  // 3. SUS (10 itemi standardizați pe scala 1 - 5; null = neselectat)
  final List<int?> _susAnswers = List<int?>.filled(10, null);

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

  bool get _hasAllNasaAnswers =>
      _mentalDemand != null &&
          _physicalDemand != null &&
          _temporalDemand != null &&
          _performance != null &&
          _effort != null &&
          _frustration != null;

  bool get _hasAllSusAnswers => _susAnswers.every((v) => v != null);

  bool get _isFormComplete =>
      _choiceSatisfaction != null && _hasAllNasaAnswers && _hasAllSusAnswers;

  int get _completedItemsCount {
    int count = _choiceSatisfaction != null ? 1 : 0;
    final nasaValues = [
      _mentalDemand,
      _physicalDemand,
      _temporalDemand,
      _performance,
      _effort,
      _frustration,
    ];
    count += nasaValues.where((v) => v != null).length;
    count += _susAnswers.where((v) => v != null).length;
    return count;
  }

  static const int _totalItemsCount = 17;

  double _calculateRawNasaTlx() {
    final sum = (_mentalDemand ?? 0) +
        (_physicalDemand ?? 0) +
        (_temporalDemand ?? 0) +
        (_performance ?? 0) +
        (_effort ?? 0) +
        (_frustration ?? 0);
    return sum / 6.0;
  }

  double _calculateSusScore() {
    double adjustedSum = 0;
    for (int i = 0; i < _susAnswers.length; i++) {
      final int value = _susAnswers[i]!;
      final bool isOddItem = (i + 1).isOdd; // 1, 3, 5, 7, 9
      adjustedSum += isOddItem ? (value - 1) : (5 - value);
    }
    return adjustedSum * 2.5;
  }

  void _submitEvaluation() {
    if (_isSubmitting || !_isFormComplete) return;
    setState(() => _isSubmitting = true);

    final score = InterfaceQuestionnaireScore(
      interfaceType: widget.interfaceType,
      choiceSatisfaction: _choiceSatisfaction!,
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
    required double? value,
    required ValueChanged<double> onChanged,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final bool isSelected = value != null;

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
                isSelected ? value.round().toString() : 'Neselectat',
                style: textTheme.labelLarge?.copyWith(
                  color: isSelected ? colorScheme.primary : colorScheme.error,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              thumbShape: isSelected
                  ? const RoundSliderThumbShape(enabledThumbRadius: 10)
                  : const RoundSliderThumbShape(enabledThumbRadius: 0),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
            ),
            child: Slider(
              value: (value ?? 50).clamp(0, 100).toDouble(),
              min: 0,
              max: 100,
              divisions: 100,
              label: isSelected ? value.round().toString() : null,
              onChanged: onChanged,
            ),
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
    final int? currentVal = _susAnswers[index];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  _susItems[index],
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (currentVal == null) ...[
                const SizedBox(width: 8),
                Text(
                  'Neselectat',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.error,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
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
                    if (_choiceSatisfaction == null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'Neselectat',
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.error,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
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
                'Atinge fiecare scală 0–100 pentru a indica valoarea explicită.',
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
              const SizedBox(height: 12),
              Text(
                'Răspunsuri completate: $_completedItemsCount / $_totalItemsCount',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: _isFormComplete
                      ? colorScheme.primary
                      : colorScheme.onSurface.withValues(alpha: 0.75),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: (_isSubmitting || !_isFormComplete)
                    ? null
                    : _submitEvaluation,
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
