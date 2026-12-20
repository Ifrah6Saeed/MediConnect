import 'package:flutter_test/flutter_test.dart';
import 'package:patient_app/main.dart';

void main() {
  testWidgets('MediConnect app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const MediConnectApp());

    expect(find.text('MediConnect'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });
}