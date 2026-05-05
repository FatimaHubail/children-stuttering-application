import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';

import 'pages/stories_page.dart';
import 'pages/account_page.dart';
import 'pages/progress_page.dart';

class MainPage extends StatefulWidget {
  final void Function(String) onLanguageChanged;
  final Locale currentLocale;

  const MainPage({
    super.key,
    required this.onLanguageChanged,
    required this.currentLocale,
  });

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    final pages = [
      StoriesPage(
        onLanguageChanged: widget.onLanguageChanged,
        currentLocale: widget.currentLocale,
      ),
      const ProgressPage(),
      const MyAccountPage(),
    ];

    return Directionality(
      textDirection: widget.currentLocale.languageCode == 'ar'
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: _currentIndex,
          children: pages,
        ),
        bottomNavigationBar: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
          child: BottomNavigationBar(
            backgroundColor: Colors.orange.withOpacity(0.4),
            elevation: 0,
            type: BottomNavigationBarType.fixed,
            currentIndex: _currentIndex,
            onTap: (index) => setState(() => _currentIndex = index),
            selectedItemColor: Colors.black,
            unselectedItemColor: Colors.black54,
            items: [
              BottomNavigationBarItem(
                icon: const Icon(Icons.book),
                label: t.stories,
              ),
              BottomNavigationBarItem(
                icon: const Icon(Icons.bar_chart),
                label: t.progress,
              ),
              BottomNavigationBarItem(
                icon: const Icon(Icons.person),
                label: t.myAccount,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
