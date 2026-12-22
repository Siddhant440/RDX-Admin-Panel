import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/screens/auth/login_screen.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_notice_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_text_field.dart';

class _PhoneAuthProvider extends AuthProvider {
  String? sentTo;
  String? verifiedCode;
  String? sendErrorMessage;
  String? verificationErrorMessage;
  bool otpSent = false;
  Completer<bool>? verificationCompleter;

  @override
  bool get loginOtpSent => otpSent;

  @override
  String? get loginPhoneNumber => sentTo;

  @override
  Future<bool> sendLoginOtp(String phoneNumber) async {
    sentTo = phoneNumber;
    errorMessage = sendErrorMessage;
    if (sendErrorMessage != null) {
      otpSent = false;
      notifyListeners();
      return false;
    }

    otpSent = true;
    notifyListeners();
    return true;
  }

  @override
  Future<bool> verifyLoginOtp(String smsCode) async {
    verifiedCode = smsCode;
    errorMessage = verificationErrorMessage;
    if (verificationErrorMessage != null) {
      notifyListeners();
      return false;
    }

    final completer = verificationCompleter;
    if (completer == null) {
      otpSent = false;
      notifyListeners();
      return true;
    }

    otpSent = false;
    isLoading = true;
    notifyListeners();
    final result = await completer.future;
    isLoading = false;
    if (!result) errorMessage = 'Unable to verify OTP. Please try again.';
    notifyListeners();
    return result;
  }
}

void main() {
  testWidgets('login card scales modestly without filling wide screens',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith((ref) => _PhoneAuthProvider())],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1100));

    final card = find.byKey(const ValueKey('login-form-card'));
    final initialCardWidth = tester.getSize(card).width;
    final initialTitleSize =
        tester.widget<Text>(find.text('Welcome back')).style!.fontSize!;
    expect(initialCardWidth, lessThan(500));

    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pump();

    final resizedCardWidth = tester.getSize(card).width;
    final resizedTitleSize =
        tester.widget<Text>(find.text('Welcome back')).style!.fontSize!;
    expect(resizedCardWidth, lessThan(500));
    expect(resizedCardWidth / initialCardWidth, closeTo(1.24, 0.02));
    expect(resizedTitleSize / initialTitleSize, closeTo(1.24, 0.02));
  });

  testWidgets('login sends and verifies an OTP for a mobile number',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = _PhoneAuthProvider();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith((ref) => auth)],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1100));

    expect(find.text('Mobile number'), findsOneWidget);
    expect(find.text('+91'), findsOneWidget);
    expect(
      tester.widget<RdxTextField>(find.byType(RdxTextField).first).hint,
      'Enter Mobile Number',
    );
    expect(find.text('Email Address'), findsNothing);
    expect(find.text('Password'), findsNothing);

    await tester.enterText(find.byType(TextFormField).first, '9876543210');
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    await tester.pump();

    expect(auth.sentTo, '+919876543210');
    expect(find.text('Verification code'), findsOneWidget);
    expect(find.text('+91'), findsOneWidget);
    expect(find.textContaining('OTP sent to'), findsNothing);
    final phoneInput = tester.widget<EditableText>(
      find.byType(EditableText).first,
    );
    final otpInput = tester.widget<EditableText>(
      find.byType(EditableText).last,
    );
    final initialPhoneFontSize = phoneInput.style.fontSize!;
    expect(otpInput.style.fontSize, closeTo(initialPhoneFontSize, 0.01));
    expect(
      tester.widget<Text>(find.text('+91')).style!.fontSize,
      closeTo(initialPhoneFontSize, 0.01),
    );

    tester.view.physicalSize = const Size(1280, 700);
    await tester.pump();

    final resizedPhoneFontSize = tester
        .widget<EditableText>(find.byType(EditableText).first)
        .style
        .fontSize!;
    final resizedOtpFontSize = tester
        .widget<EditableText>(find.byType(EditableText).last)
        .style
        .fontSize!;
    expect(resizedPhoneFontSize, lessThan(initialPhoneFontSize));
    expect(resizedOtpFontSize, closeTo(resizedPhoneFontSize, 0.01));
    expect(
      tester.widget<Text>(find.text('+91')).style!.fontSize,
      closeTo(resizedPhoneFontSize, 0.01),
    );

    final mobileLabelRow = find
        .ancestor(
          of: find.text('Change'),
          matching: find.byType(Row),
        )
        .first;
    expect(
      find.descendant(
        of: mobileLabelRow,
        matching: find.text('Mobile number'),
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.tap(find.text('Verify OTP'));
    await tester.pumpAndSettle();

    expect(auth.verifiedCode, '123456');
    expect(find.text('Verification code'), findsNothing);
  });

  testWidgets('keeps the OTP form visible when account verification fails',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = _PhoneAuthProvider()
      ..verificationCompleter = Completer<bool>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith((ref) => auth)],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1100));

    await tester.enterText(find.byType(TextFormField).first, '9876543210');
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.tap(find.text('Verify OTP'));
    await tester.pump();

    expect(auth.verifiedCode, '123456');
    expect(find.text('Mobile number'), findsOneWidget);
    expect(find.text('Verification code'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).last)
          .controller
          ?.text,
      '123456',
    );

    auth.verificationCompleter!.complete(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Mobile number'), findsOneWidget);
    expect(find.text('Verification code'), findsOneWidget);
    expect(find.text('Request new OTP'), findsNothing);
    expect(find.text('Verify OTP'), findsOneWidget);
    expect(find.textContaining('Resend in'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).last)
          .controller
          ?.text,
      '123456',
    );
  });

  testWidgets('shows OTP request and verification errors in dialogs',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = _PhoneAuthProvider()
      ..sendErrorMessage = 'Unable to verify this app. Please try again later.';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith((ref) => auth)],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1100));

    await tester.enterText(find.byType(TextFormField).first, '9876543210');
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();

    expect(find.byType(RdxNoticeDialog), findsOneWidget);
    expect(
      find.text('Unable to verify this app. Please try again later.'),
      findsOneWidget,
    );

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    auth.sendErrorMessage = null;
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    auth.verificationErrorMessage = 'The OTP is incorrect. Try again.';
    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.tap(find.text('Verify OTP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(RdxNoticeDialog), findsOneWidget);
    expect(find.text('The OTP is incorrect. Try again.'), findsOneWidget);
  });
}
