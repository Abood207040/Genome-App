import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:genome/service/appointment_status_listener.dart';
import 'package:genome/service/notification_service.dart';
import 'package:flutter/widgets.dart';
import 'dart:io';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:translator/translator.dart';

import 'firebase_options.dart';

// Providers
import 'package:genome/src/theme_provider.dart';
import 'package:genome/src/utils/language_provider.dart';
import 'package:genome/src/utils/user_provider.dart';
import 'package:genome/src/utils/router_service.dart';

// Screens
import 'package:genome/screens/home_screen.dart';
import 'package:genome/screens/PatientAppointment.dart';
import 'package:genome/screens/settings.dart';
import 'package:genome/src/auth/secure_account_screen.dart';
import 'package:genome/src/auth/verified_success_screen.dart';
import 'src/onboarding/onboarding_screen.dart';
import 'src/auth/auth_screen.dart';
import 'src/book/book_appointment_page.dart';
import 'src/chat/chat_screen.dart';
import 'src/book/desies_detection_screen.dart';
import 'src/base_layout.dart';



Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: ".env");
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // ✅ init local notifications (مرة واحدة)
  await LocalNotificationService.instance.init();

  // Request battery optimization exemption for background notifications
  await _requestBatteryOptimizationExemption();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
      ],
      child: const GenoraApp(),
    ),
  );
}

// ===============================
// 🌐 Translation Service
// ===============================
class TranslatorService {
  final GoogleTranslator _translator = GoogleTranslator();

  Future<String> translateText(String text, String toLang) async {
    if (text.trim().isEmpty) return text;
    try {
      final translation = await _translator.translate(text, to: toLang);
      return translation.text;
    } catch (_) {
      return text;
    }
  }
}

final translatorService = TranslatorService();

// Request battery optimization exemption for background notifications
Future<void> _requestBatteryOptimizationExemption() async {
  // Note: Battery optimization exemption would require additional native Android code
  // For now, we'll rely on the user manually disabling battery optimization for the app
  print('🔋 Background execution configured - user should disable battery optimization manually');
}

// ===============================
// 📄 Auto Translate Widgets
// ===============================
class AutoTranslateText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  const AutoTranslateText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, langProvider, _) {
        final langCode = langProvider.locale.languageCode;
        return FutureBuilder<String>(
          future: translatorService.translateText(text, langCode),
          builder: (context, snapshot) {
            return Text(
              snapshot.data ?? text,
              style: style,
              textAlign: textAlign,
              maxLines: maxLines,
              overflow: overflow,
            );
          },
        );
      },
    );
  }
}

class AutoTranslateTextField extends StatelessWidget {
  final String hintText;
  final TextEditingController? controller;
  final bool obscureText;
  final TextInputType? keyboardType;

  const AutoTranslateTextField({
    super.key,
    required this.hintText,
    this.controller,
    this.obscureText = false,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, langProvider, _) {
        final langCode = langProvider.locale.languageCode;
        return FutureBuilder<String>(
          future: translatorService.translateText(hintText, langCode),
          builder: (context, snapshot) {
            return TextFormField(
              controller: controller,
              obscureText: obscureText,
              keyboardType: keyboardType,
              decoration: InputDecoration(
                hintText: snapshot.data ?? hintText,
                border: const OutlineInputBorder(),
              ),
            );
          },
        );
      },
    );
  }
}

// ===============================
// 🏁 Main App
// ===============================
class GenoraApp extends StatefulWidget {
  const GenoraApp({super.key});

  @override
  State<GenoraApp> createState() => _GenoraAppState();
}

class _GenoraAppState extends State<GenoraApp> with WidgetsBindingObserver {
  String _initialRoute = '/onboarding';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeRouteAndListeners();
  }


  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    switch (state) {
      case AppLifecycleState.resumed:
        print('📱 App resumed to foreground - listeners should be active');
        // Ensure listeners are still active when returning to foreground
        _ensureListenersActive();
        break;
      case AppLifecycleState.inactive:
        print('📱 App inactive');
        break;
      case AppLifecycleState.paused:
        print('📱 App paused (background) - listeners should continue working');
        // App is now in background, listeners should still work
        break;
      case AppLifecycleState.detached:
        print('📱 App detached (terminated) - stopping listeners');
        // App is being terminated, stop listeners
        _cleanupOnTerminate();
        break;
      case AppLifecycleState.hidden:
        print('📱 App hidden');
        break;
    }
  }

  void _ensureListenersActive() {
    // This method could be used to restart listeners if needed
    print('🔄 Ensuring listeners are active');
  }

  void _cleanupOnTerminate() {
    // Stop listeners when app is terminated
    AppointmentStatusListener.instance.stop();
    CustomerServiceNotificationListener.instance.stop();
  }

  Future<void> _initializeRouteAndListeners() async {
    try {
      final route = await RouterService.getInitialRoute();

      // ✅ لو user موجود → ابدأ Listener بتاع status changes
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        print('🎯 Starting notification listeners for user: ${user.uid}');
        await AppointmentStatusListener.instance.startForPatient(user.uid);
        await CustomerServiceNotificationListener.instance.startForPatient(user.uid);
        print('✅ All notification listeners started');
      }

      if (mounted) {
        setState(() {
          _initialRoute = route.isNotEmpty ? route : '/onboarding';
          _isLoading = false;
        });
      }
    } catch (e, stackTrace) {
      debugPrint('Init route error: $e');
      debugPrint('$stackTrace');
      if (mounted) {
        setState(() {
          _initialRoute = '/onboarding';
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    // optional: stop listener when app disposed (usually not needed)
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    return Consumer2<ThemeProvider, LanguageProvider>(
      builder: (context, themeProvider, languageProvider, _) {
        return MaterialApp(
          title: 'Genora',
          debugShowCheckedModeBanner: false,

          theme: themeProvider.lightTheme,
          darkTheme: themeProvider.darkTheme,
          themeMode: themeProvider.currentTheme,

          locale: languageProvider.locale,
          supportedLocales: const [
            Locale('en', ''),
            Locale('ar', ''),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],

          initialRoute: _initialRoute,

          routes: {
            '/onboarding': (context) => const BaseLayout(
                  child: OnboardingScreen(),
                  showThemeButton: false,
                ),
            '/auth': (context) => const BaseLayout(child: AuthScreen()),
            '/secure': (context) =>
                const BaseLayout(child: SecureAccountScreen()),
            '/verified': (context) =>
                const BaseLayout(child: VerifiedSuccessScreen()),
            '/home': (context) =>
                const BaseLayout(child: HomeScreen(), showThemeButton: false),
            '/settings': (context) => BaseLayout(child: SettingPage()),
            '/book': (context) =>
                const BaseLayout(child: BookAppointmentPage()),
            '/chat': (context) => const BaseLayout(child: ChatScreen()),
            '/Disease': (context) =>
                const BaseLayout(child: DiseaseDetectionScreen()),
            '/PatientAppointment': (context) => const BaseLayout(
                  child: MyAppointmentsPage(),
                  showThemeButton: false,
                ),
          },
        );
      },
    );
  }
}
