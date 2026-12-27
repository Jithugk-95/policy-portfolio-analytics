import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:policy_portfolio_dashboard/main.dart';
import 'package:policy_portfolio_dashboard/providers/portfolio_provider.dart';
import 'package:policy_portfolio_dashboard/screens/login_screen.dart';

class _StubPortfolioNotifier extends PortfolioNotifier {
  final PortfolioState initialState;
  bool signInCalled = false;
  bool demoCalled = false;

  _StubPortfolioNotifier(this.initialState);

  @override
  PortfolioState build() => initialState;

  @override
  Future<void> signInWithGoogle() async {
    signInCalled = true;
  }

  @override
  void enterDemoMode() {
    demoCalled = true;
  }
}

void main() {
  testWidgets('App renders welcome screen with supported entry options', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: PolicyPortfolioApp()));

    expect(find.text('Policy Portfolio Analytics'), findsOneWidget);
    expect(
      find.text("Your Family's Policy & Premium Tracker"),
      findsOneWidget,
    );
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Try Demo Mode'), findsOneWidget);
    expect(find.text('Import Data'), findsNothing);
  });

  testWidgets('Welcome screen handles small screen and large text without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          portfolioProvider.overrideWith(
            () => _StubPortfolioNotifier(const PortfolioState()),
          ),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(2.0),
            ),
            child: LoginScreen(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Try Demo Mode'), findsOneWidget);
  });

  testWidgets('Welcome screen triggers sign-in and demo actions', (
    WidgetTester tester,
  ) async {
    final stub = _StubPortfolioNotifier(const PortfolioState());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [portfolioProvider.overrideWith(() => stub)],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    expect(stub.signInCalled, isTrue);

    await tester.tap(find.text('Try Demo Mode'));
    await tester.pump();
    expect(stub.demoCalled, isTrue);
  });

  testWidgets('Welcome screen styles loading, error and cancelled states', (
    WidgetTester tester,
  ) async {
    // Loading state
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          portfolioProvider.overrideWith(
            () => _StubPortfolioNotifier(
              const PortfolioState(isLoading: true),
            ),
          ),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('Signing in...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Error state
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('error-scope'),
        overrides: [
          portfolioProvider.overrideWith(
            () => _StubPortfolioNotifier(
              const PortfolioState(error: 'Google Sign-In failed: network down'),
            ),
          ),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump();
    expect(find.text("Couldn't sign in"), findsOneWidget);
    expect(
      find.text('Google Sign-In failed: network down'),
      findsOneWidget,
    );

    // Cancelled state
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('cancelled-scope'),
        overrides: [
          portfolioProvider.overrideWith(
            () => _StubPortfolioNotifier(
              const PortfolioState(
                error:
                    'Google Sign-In failed: GoogleSignInException(canceled)',
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('Sign-in cancelled'), findsOneWidget);
    expect(find.text("Couldn't sign in"), findsNothing);
  });

  testWidgets('Welcome screen handles dark system theme without losing light palette', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          portfolioProvider.overrideWith(
            () => _StubPortfolioNotifier(const PortfolioState()),
          ),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, const Color(0xFFF8FAFC));
  });
}
