import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/auth/presentation/widgets/auth_text_field.dart';

void main() {
  testWidgets('forwards the focus node and input action', (tester) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AuthTextField(
            focusNode: focusNode,
            hintText: 'البريد الإلكتروني',
            textInputAction: TextInputAction.next,
          ),
        ),
      ),
    );

    expect(focusNode.hasFocus, isFalse);

    focusNode.requestFocus();
    await tester.pump();

    expect(focusNode.hasFocus, isTrue);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode, same(focusNode));
    expect(field.textInputAction, TextInputAction.next);
  });
}
