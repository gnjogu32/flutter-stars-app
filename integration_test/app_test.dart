import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:starpage/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('application starts on the auth wrapper', (tester) async {
    app.main();

    // Keep pumping a bounded number of frames. The full app starts background
    // services and video animations, so pumpAndSettle can wait indefinitely.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      if (find.byType(app.AuthWrapper).evaluate().isNotEmpty) break;
    }

    expect(find.byType(app.AuthWrapper), findsOneWidget);
  });
}
