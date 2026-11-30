import 'package:coursaty_student_and_teacher/core/platform/desktop_back_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Backspace counts as typing only inside a text field', (
    tester,
  ) async {
    final button = FocusNode();
    addTearDown(button.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const TextField(),
              TextButton(
                focusNode: button,
                onPressed: () {},
                child: const Text('x'),
              ),
            ],
          ),
        ),
      ),
    );

    // Nothing focused: Backspace goes back.
    expect(DesktopBackNavigationTestHooks.isTyping(), isFalse);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(DesktopBackNavigationTestHooks.isTyping(), isTrue);

    // A focused button is not typing either.
    button.requestFocus();
    await tester.pump();
    expect(DesktopBackNavigationTestHooks.isTyping(), isFalse);
  });
}
