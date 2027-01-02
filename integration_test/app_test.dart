import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:starpage/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('application starts on the auth wrapper', (tester) async {
    await tester.pumpWidget(const app.MyApp());
    await tester.pump();

    expect(find.byType(app.AuthWrapper), findsOneWidget);
  });
}
