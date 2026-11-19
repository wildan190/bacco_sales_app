import 'package:flutter_test/flutter_test.dart';
import 'package:bacco_sales_app/main.dart';

void main() {
  testWidgets('Bacco app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const BaccoApp());
    expect(find.byType(BaccoApp), findsOneWidget);
  });
}
