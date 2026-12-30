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

class PolicyPortfolioApp extends ConsumerStatefulWidget {
  const PolicyPortfolioApp({super.key});

  @override
  ConsumerState<PolicyPortfolioApp> createState() => _PolicyPortfolioAppState();
}

class _PolicyPortfolioAppState extends ConsumerState<PolicyPortfolioApp> {
  late final GoRouter _router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Consumer(
          builder: (context, ref, _) {
            final isAuthenticated = ref.watch(
              portfolioProvider.select((s) => s.isSignedIn || s.isDemoMode),
            );
            return isAuthenticated
                ? const DashboardScreen()
                : const LoginScreen();
          },
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);

    return MaterialApp.router(
      title: 'Policy Portfolio Analytics',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      routerConfig: _router,
    );
  }
}
