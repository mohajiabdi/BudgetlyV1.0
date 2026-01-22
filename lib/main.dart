import 'package:budgetly/core/widgets/lock_gate.dart' show LockGate;
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';

// Providers
import 'providers/theme_provider.dart';
import 'providers/nav_provider.dart';
import 'features/books/providers/books_provider.dart';
import 'features/books/data/books_repo.dart';
import 'features/books/ledgers/providers/ledger_provider.dart';

// Screens
import 'features/auth/login_screen.dart';
import 'core/widgets/app_scaffold.dart';
import 'features/home/home_screen.dart';
import 'features/books/books_screen.dart';
import 'features/recurring/reports_screen.dart';
import 'features/settings/settings_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const BudgetlyApp());
}

class BudgetlyApp extends StatelessWidget {
  const BudgetlyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()..load()),
        ChangeNotifierProvider(create: (_) => NavProvider()),
        ChangeNotifierProvider(create: (_) => BooksProvider(BooksRepo())),
        ChangeNotifierProvider(create: (_) => LedgerProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: "Budgetly",
            theme: theme.theme,
            home: StreamBuilder<User?>(
              stream: FirebaseAuth.instance.authStateChanges(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  );
                }

                final user = snap.data;
                if (user == null) return const LoginScreen();
                return LockGate(child: const MainShell());
              },
            ),
          );
        },
      ),
    );
  }
}

class MainShell extends StatelessWidget {
  const MainShell({super.key});

  static const _tabs = [
    _TabItem(title: "Home", widget: HomeScreen(), icon: Icons.home_rounded),
    _TabItem(title: "Books", widget: BooksScreen(), icon: Icons.book_rounded),
    _TabItem(
      title: "Reports",
      widget: ReportsScreen(),
      icon: Icons.bar_chart_rounded,
    ),
    _TabItem(
      title: "Settings",
      widget: SettingsScreen(),
      icon: Icons.settings_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavProvider>();
    final tab = _tabs[nav.index];

    return AppScaffold(
      currentIndex: nav.index,
      onIndexChanged: nav.setIndex,
      items: _tabs
          .map(
            (t) => BottomNavigationBarItem(icon: Icon(t.icon), label: t.title),
          )
          .toList(),
      body: tab.widget,
    );
  }
}

class _TabItem {
  final String title;
  final Widget widget;
  final IconData icon;

  const _TabItem({
    required this.title,
    required this.widget,
    required this.icon,
  });
}
