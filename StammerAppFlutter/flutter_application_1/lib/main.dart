// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'pages/login_page.dart';
import '../main_page.dart';
import 'services/auth_service.dart';
import 'package:google_fonts/google_fonts.dart';
import 'pages/add_child_dialog.dart';

/// Global RouteObserver instance — subscribe RouteAware widgets to this
/// to get lifecycle callbacks (e.g., didPopNext) when they become visible.
final RouteObserver<ModalRoute<void>> routeObserver =
    RouteObserver<ModalRoute<void>>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  Locale _locale = const Locale('en');
  bool _isLoading = true;
  bool _isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    final token = await AuthService().getToken();
    if (!mounted) return;
    setState(() {
      _isLoggedIn = token != null && token.isNotEmpty;
      _isLoading = false;
    });
  }

  void _changeLanguage(String code) {
    setState(() {
      _locale = Locale(code);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const MaterialApp(
        home: Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: _locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      navigatorObservers: [routeObserver], // <<-- register the observer here
      theme: ThemeData(
        textTheme: _locale.languageCode == 'ar'
            ? GoogleFonts.tajawalTextTheme()
            : GoogleFonts.quicksandTextTheme(),
        fontFamily: _locale.languageCode == 'ar'
            ? GoogleFonts.tajawal().fontFamily
            : GoogleFonts.quicksand().fontFamily,
      ),
      routes: {
        '/addChild': (context) => const AddChildDialog(),
      },
      home: _isLoggedIn
          ? MainPage(
              onLanguageChanged: _changeLanguage,
              currentLocale: _locale,
            )
          : const LoginPage(),
    );
  }
}
