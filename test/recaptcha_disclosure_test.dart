import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/widgets/reusable_widgets/recaptcha_disclosure.dart';

void main() {
  testWidgets('shows reCAPTCHA attribution and policy links', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RecaptchaDisclosure(),
        ),
      ),
    );

    expect(
      find.text('This site is protected by reCAPTCHA and the Google'),
      findsOneWidget,
    );
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Terms of Service'), findsOneWidget);
  });
}
