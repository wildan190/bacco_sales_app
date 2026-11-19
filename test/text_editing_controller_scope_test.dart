import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bacco_sales_app/widgets/text_editing_controller_scope.dart';

void main() {
  testWidgets('dialog controller stays valid through its exit transition', (
    tester,
  ) async {
    late TextEditingController controller;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                showDialog<void>(
                  context: context,
                  builder: (dialogContext) => TextEditingControllerScope(
                    initialValues: const [''],
                    builder: (context, controllers) {
                      controller = controllers.first;
                      return AlertDialog(
                        content: TextField(controller: controller),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            child: const Text('Close'),
                          ),
                        ],
                      );
                    },
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'value');
    await tester.tap(find.text('Close'));
    expect(controller.text, 'value');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
