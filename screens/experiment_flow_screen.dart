import 'package:bookdup/screens/swipe_experiment_screen.dart';
import 'package:flutter/material.dart';
import '../models/experiment_models.dart';
import '../services/experiment_session_controller.dart';
import 'experiment_summary_screen.dart';
import 'interface_evaluation_screen.dart';
import 'list_experiment_screen.dart';

class ExperimentFlowScreen extends StatefulWidget {
  final int? bookLimit;

  const ExperimentFlowScreen({
    super.key,
    this.bookLimit,
  });

  @override
  State<ExperimentFlowScreen> createState() => _ExperimentFlowScreenState();
}

class _ExperimentFlowScreenState extends State<ExperimentFlowScreen> {
  final ExperimentSessionController _sessionController =
  ExperimentSessionController();

  bool _isInitializing = true;
  bool _isTransitioning = false;

  @override
  void initState() {
    super.initState();
    _initFlow();
  }

  Future<void> _initFlow() async {
    if (_sessionController.participantId.isEmpty) {
      await _sessionController.initializeSession();
    }
    if (!mounted) return;
    setState(() => _isInitializing = false);
  }

  Future<void> _onInterfaceCompleted() async {
    if (_isTransitioning) return;
    setState(() => _isTransitioning = true);
    try {
      await Future.sync(() => _sessionController.completeCurrentInterface());
    } finally {
      if (mounted) {
        setState(() => _isTransitioning = false);
      }
    }
  }

  void _onQuestionnaireSubmitted(InterfaceQuestionnaireScore score) {
    if (!mounted) return;
    setState(() {});
  }

  double _stepProgress(ExperimentStep step) {
    switch (step) {
      case ExperimentStep.firstInterface:
        return 0.2;
      case ExperimentStep.firstQuestionnaire:
        return 0.4;
      case ExperimentStep.secondInterface:
        return 0.6;
      case ExperimentStep.secondQuestionnaire:
        return 0.8;
      case ExperimentStep.readyForExport:
        return 1.0;
    }
  }

  Widget _buildInterfaceWidget(
      ExperimentInterfaceType type,
      ExperimentStep step,
      ) {
    switch (type) {
      case ExperimentInterfaceType.swipe:
        return SwipeExperimentScreen(
          key: ValueKey('step_swipe_interface_${step.name}'),
          bookLimit: widget.bookLimit,
          onCompleted: _onInterfaceCompleted,
        );
      case ExperimentInterfaceType.list:
        return ListExperimentScreen(
          key: ValueKey('step_list_interface_${step.name}'),
          bookLimit: widget.bookLimit,
          onCompleted: _onInterfaceCompleted,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitializing) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final step = _sessionController.currentStep;

    return PopScope(
      canPop: step == ExperimentStep.readyForExport,
      child: _buildStepBody(context, step),
    );
  }

  Widget _buildStepBody(BuildContext context, ExperimentStep step) {
    if (step == ExperimentStep.readyForExport) {
      return const ExperimentSummaryScreen();
    }

    if (step == ExperimentStep.firstQuestionnaire ||
        step == ExperimentStep.secondQuestionnaire) {
      final targetInterface = _sessionController.questionnaireInterfaceType ??
          ExperimentInterfaceType.swipe;

      return InterfaceEvaluationScreen(
        key: ValueKey('questionnaire_${step.name}_${targetInterface.name}'),
        interfaceType: targetInterface,
        onSubmitted: _onQuestionnaireSubmitted,
      );
    }

    final activeInterface =
        _sessionController.currentInterfaceType ?? ExperimentInterfaceType.swipe;

    final String partLabel = step == ExperimentStep.firstInterface
        ? 'Partea 1 din 2'
        : 'Partea 2 din 2';
    final String modeLabel =
    activeInterface == ExperimentInterfaceType.swipe ? 'Swipe' : 'Listă';

    return Scaffold(
      appBar: AppBar(
        title: Text('$partLabel • $modeLabel'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: LinearProgressIndicator(
            value: _stepProgress(step),
            minHeight: 3,
          ),
        ),
      ),
      body: Stack(
        children: [
          _buildInterfaceWidget(activeInterface, step),
          if (_isTransitioning)
            const ColoredBox(
              color: Colors.black26,
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
