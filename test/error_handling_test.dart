import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/errors/app_exception.dart';
import 'package:rdx_admin/core/errors/error_handler.dart';
import 'package:rdx_admin/core/errors/error_mapper.dart';

void main() {
  group('ErrorMapper', () {
    test('maps Firebase authentication errors to safe messages', () {
      final error = FirebaseAuthException(
        code: 'invalid-verification-code',
        message: 'sensitive provider details',
      );

      final mapped = ErrorMapper.map(error);

      expect(mapped, isA<ValidationException>());
      expect(mapped.message,
          'That code is incorrect. Please check and try again.');
      expect(mapped.technicalMessage, contains('sensitive provider details'));
      expect(mapped.cause, same(error));
    });

    test('maps Firebase permissions errors distinctly', () {
      final mapped = ErrorMapper.map(
        FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
        ),
      );

      expect(mapped, isA<PermissionException>());
      expect(mapped.message,
          'You do not have permission to access this information.');
    });
  });

  test('guard returns successful results unchanged', () async {
    final result = await ErrorHandler.guard(
      () async => 'success',
      context: 'test',
    );

    expect(result, 'success');
  });

  test('guard maps failures and preserves their cause', () async {
    final original = StateError('technical details');

    await expectLater(
      ErrorHandler.guard<String>(() async => throw original),
      throwsA(
        isA<UnknownException>().having(
          (error) => error.cause,
          'cause',
          same(original),
        ),
      ),
    );
  });
}
