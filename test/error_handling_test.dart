import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/errors/app_exception.dart';
import 'package:rdx_admin/core/errors/error_handler.dart';
import 'package:rdx_admin/core/errors/error_mapper.dart';
import 'package:rdx_admin/core/errors/network_exception_handler.dart';

void main() {
  group('ErrorMapper', () {
    test('maps Firebase authentication errors to safe messages', () {
      final error = FirebaseAuthException(
        code: 'invalid-verification-code',
        message: 'sensitive provider details',
      );

      final mapped = ErrorMapper.map(error);

      expect(mapped, isA<ValidationException>());
      expect(mapped.message, 'The OTP is incorrect. Try again.');
      expect(mapped.technicalMessage, contains('sensitive provider details'));
      expect(mapped.cause, same(error));
    });

    test('maps internal phone-auth failures without exposing provider text',
        () {
      final error = FirebaseAuthException(
        code: 'internal-error',
        message: 'An internal AuthError has occurred',
      );

      final mapped = ErrorMapper.map(error);

      expect(mapped, isA<NetworkException>());
      expect(mapped.message, contains('Check your internet connection'));
      expect(mapped.message, isNot(contains('AuthError')));
      expect(mapped.technicalMessage, contains('AuthError'));
    });

    test('maps phone-auth connectivity failures to actionable guidance', () {
      final mapped = ErrorMapper.map(
        FirebaseAuthException(
          code: 'network-request-failed',
          message: 'technical connection details',
        ),
      );

      expect(mapped, isA<NetworkException>());
      expect(mapped.message, contains('No internet connection'));
      expect(mapped.message, isNot(contains('technical connection details')));
    });

    test('explains Firebase OTP throttling without blaming user attempts', () {
      final mapped = ErrorMapper.map(
        FirebaseAuthException(
          code: 'too-many-requests',
          message: 'We have blocked all requests from this device.',
        ),
      );

      expect(mapped, isA<RateLimitException>());
      expect(mapped.message, contains('temporarily blocked OTP requests'));
      expect(mapped.message, contains('does not necessarily mean'));
      expect(mapped.message, contains('Firebase-authorized domain'));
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

    test('maps unavailable Firebase services to actionable network guidance',
        () {
      final mapped = ErrorMapper.map(
        FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
        ),
      );

      expect(mapped, isA<NetworkException>());
      expect(mapped.message, contains('No internet connection'));
      expect(mapped.message, contains('Check your connection'));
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

  test('internet preflight rejects an offline action immediately', () async {
    await expectLater(
      NetworkExceptionHandler.ensureInternetAvailable(
        checkInternetAccess: () async => false,
      ),
      throwsA(
        isA<NetworkException>().having(
          (error) => error.message,
          'message',
          contains('No internet connection'),
        ),
      ),
    );
  });

  test('internet preflight allows an online action', () async {
    await expectLater(
      NetworkExceptionHandler.ensureInternetAvailable(
        checkInternetAccess: () async => true,
      ),
      completes,
    );
  });
}
