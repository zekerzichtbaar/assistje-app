import 'package:assistje/core/widgets/close_keyboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, FocusNode button) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Column(
            children: [
              const TextField(),
              TextButton(
                focusNode: button,
                onPressed: () {
                  closeKeyboard();
                  showModalBottomSheet<void>(
                    context: context,
                    builder: (sheet) => TextButton(
                      onPressed: () => Navigator.pop(sheet),
                      child: const Text('dicht'),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  testWidgets('the keyboard stays away after a sheet closes', (tester) async {
    await pump(tester, FocusNode());
    await tester.showKeyboard(find.byType(TextField));
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('dicht'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('a focused button keeps its focus', (tester) async {
    final button = FocusNode();
    await pump(tester, button);
    button.requestFocus();
    await tester.pump();
    closeKeyboard();
    await tester.pump();
    expect(button.hasPrimaryFocus, isTrue);
  });
}
