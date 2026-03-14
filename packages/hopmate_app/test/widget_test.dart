import 'package:flutter_test/flutter_test.dart';
import 'package:hopmate/main.dart';

void main() {
  testWidgets('HopMate app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const HopMateApp());
    expect(find.text('HopMate'), findsWidgets);
  });
}
