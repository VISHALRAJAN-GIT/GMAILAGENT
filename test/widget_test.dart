import 'package:flutter_test/flutter_test.dart';
import 'package:mail_ai_agent/main.dart';

void main() {
  testWidgets('App launches smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MailAIAgentApp());
    expect(find.byType(MailAIAgentApp), findsOneWidget);
  });
}
