import 'package:bookdup/screens/experiment_flow_screen.dart';
import 'package:bookdup/services/experiment_session_controller.dart';
import 'package:bookdup/services/participant_manager.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/participant_setup_screen.dart';
import 'services/local_book_service.dart';
import 'theme/app_theme.dart';

const String kStudyConsentAcceptedKey = 'study_consent_accepted';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  bool hasConsent = false;
  String? startupError;

  try {
    // Generăm sau preluăm identificatorul unic pseudonimizat al sesiunii
    await ParticipantManager.getOrAssignParticipantId();

    // Inițializăm controller-ul sesiunii experimentale
    await ExperimentSessionController().initializeSession();

    // Încărcăm catalogul local din assets/books.json (offline-first)
    await LocalBookService().loadBooks();

    final prefs = await SharedPreferences.getInstance();
    hasConsent = prefs.getBool(kStudyConsentAcceptedKey) ?? false;
  } catch (e) {
    startupError = 'A apărut o eroare la inițializarea aplicației: $e';
    debugPrint(startupError);
  }

  runApp(
    BookdUpApp(
      hasAcceptedConsent: hasConsent,
      startupError: startupError,
    ),
  );
}

class BookdUpApp extends StatelessWidget {
  final bool hasAcceptedConsent;
  final String? startupError;

  const BookdUpApp({
    super.key,
    required this.hasAcceptedConsent,
    this.startupError,
  });

  @override
  Widget build(BuildContext context) {
    Widget homeWidget;
    if (startupError != null) {
      homeWidget = _StartupErrorScreen(message: startupError!);
    } else if (hasAcceptedConsent) {
      homeWidget = const ExperimentFlowScreen();
    } else {
      homeWidget = const ParticipantSetupScreen();
    }

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: "Book'd Up",
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: homeWidget,
      debugShowCheckedModeBanner: false,
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  final String message;

  const _StartupErrorScreen({required this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Book'd Up")),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            message,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}