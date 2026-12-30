import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:policy_portfolio_dashboard/main.dart';

void main() {
  testWidgets('App renders login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: PolicyPortfolioApp()));
    expect(find.text('Policy Portfolio\nAnalytics'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });
}
