import 'package:depouch/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('DePouch renders onboarding flow when no profile exists',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const DePouchApp());
    await tester.pumpAndSettle();

    expect(find.textContaining('baseline'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });
}
