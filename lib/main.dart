import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers/portfolio_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const ProviderScope(child: PolicyPortfolioApp()));
}

class PolicyPortfolioApp extends ConsumerWidget {
  const PolicyPortfolioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAuthenticated = ref.watch(
      portfolioProvider.select((s) => s.isSignedIn || s.isDemoMode),
    );
    final themeMode = ref.watch(themeProvider);

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => isAuthenticated
              ? const DashboardScreen()
              : const LoginScreen(),
        ),
      ],
    );

    return MaterialApp.router(
      title: 'Policy Portfolio Analytics',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      routerConfig: router,
    );
  }
}
