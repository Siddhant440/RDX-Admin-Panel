import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../core/auth/role_permissions.dart';
import '../models/user_role.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  void _log(String message) {
    if (kDebugMode) debugPrint('[AuthProvider] $message');
  }

  /// True as soon as any Firebase app has been initialized.
  static bool get _firebaseReady => Firebase.apps.isNotEmpty;

  AuthService? _service;
  bool _previewSignedOut = false;
  UserRole _role = UserRole.unknown;
  bool _roleLoading = false;
  bool _roleResolved = false;
  String? _roleLoadError;
  StreamSubscription<User?>? _authStateSubscription;
  StreamSubscription<bool>? _disabledStatusSubscription;
  String? _disabledStatusUid;

  AuthService? get _safeService {
    if (!_firebaseReady) return null;
    return _service ??= AuthService();
  }

  User? get user => _safeService?.currentUser;
  bool get isLoggedIn => !_firebaseReady ? !_previewSignedOut : user != null;
  bool get isResolvingAccess =>
      _firebaseReady && user != null && !_roleResolved;
  bool get canAccessApp => !_firebaseReady
      ? isLoggedIn
      : user != null && _roleResolved && isRestaurantUser;

  UserRole get role => _role;
  bool get isAdmin => _role.isAdmin;
  bool get isStaff => _role.isStaff;
  bool get isRestaurantUser => _role.isRestaurantUser;
  bool get roleLoading => _roleLoading;

  RolePermissions get permissions => RolePermissions(_role);

  bool isLoading = false;
  String? errorMessage;
  String? _loginVerificationId;
  String? _reauthVerificationId;
  String? _loginPhoneNumber;
  bool _reauthenticationVerified = false;

  bool get loginOtpSent => _loginVerificationId != null;
  String? get loginPhoneNumber => _loginPhoneNumber;
  String? get reauthenticationPhoneNumber => user?.phoneNumber;
  bool get reauthenticationOtpSent => _reauthVerificationId != null;
  bool get reauthenticationVerified => _reauthenticationVerified;

  void clearLoginOtp() {
    _loginVerificationId = null;
    _loginPhoneNumber = null;
    errorMessage = null;
    notifyListeners();
  }

  AuthProvider() {
    final service = _safeService;
    if (service != null) {
      _authStateSubscription = service.authStateChanges.listen((user) async {
        if (user == null) {
          _log('Firebase auth state changed: signed out.');
          _stopWatchingDisabledStatus();
          _role = UserRole.unknown;
          _roleResolved = false;
          notifyListeners();
          return;
        }
        _log('Firebase auth state changed: signed in.');
        _watchDisabledStatus(service, user.uid);
        // The active OTP flow owns role verification. Avoid a
        // duplicate claim fetch from the auth-state event.
        if (isLoading || _roleLoading || _roleResolved) return;
        await _loadRole();
      });
      // Initial load if already signed in.
      if (service.currentUser != null) {
        _watchDisabledStatus(service, service.currentUser!.uid);
        _loadRole();
      }
    }
  }

  void _watchDisabledStatus(AuthService service, String uid) {
    if (_disabledStatusUid == uid) return;
    _disabledStatusUid = uid;
    unawaited(_disabledStatusSubscription?.cancel());
    _disabledStatusSubscription =
        service.watchManagedAccountDisabled(uid).listen(
      (disabled) {
        if (!disabled || service.currentUser?.uid != uid) return;
        _log('Managed account was disabled; signing out.');
        errorMessage = 'This account is inactive. Contact an administrator.';
        unawaited(signOut());
      },
      onError: (Object error, StackTrace stackTrace) {
        _log('Managed account status watch failed (${error.runtimeType}).');
      },
    );
  }

  void _stopWatchingDisabledStatus() {
    _disabledStatusUid = null;
    final subscription = _disabledStatusSubscription;
    _disabledStatusSubscription = null;
    if (subscription != null) unawaited(subscription.cancel());
  }

  @override
  void dispose() {
    unawaited(_authStateSubscription?.cancel());
    _stopWatchingDisabledStatus();
    super.dispose();
  }

  Future<void> _loadRole() async {
    final service = _safeService;
    if (service == null) {
      _log('Using preview-mode role access (Firebase unavailable).');
      // Preview mode without Firebase → treat as admin so UI is fully visible.
      _role = UserRole.admin;
      _roleResolved = true;
      notifyListeners();
      return;
    }

    _roleLoading = true;
    _roleLoadError = null;
    _log('Starting account role verification.');
    notifyListeners();
    try {
      _role = await service.fetchRole(forceRefresh: true);
      _log('Account role verification completed (role: ${_role.name}).');
    } catch (error) {
      _log('Role verification failed (${error.runtimeType}).');
      _role = UserRole.unknown;
      _roleLoadError = error.toString();
    } finally {
      _roleResolved = true;
      _roleLoading = false;
      notifyListeners();
    }
  }

  /// Call after an admin changes your role claim so the app picks it up.
  Future<void> refreshRole() async {
    final service = _safeService;
    if (service == null) {
      _log('Role refresh skipped: Firebase is not initialized.');
      return;
    }
    _roleLoading = true;
    _log('Role refresh started.');
    notifyListeners();
    try {
      _role = await service.refreshRole();
      _log('Role refresh completed (role: ${_role.name}).');
    } catch (error) {
      _log('Role refresh failed (${error.runtimeType}).');
      rethrow;
    } finally {
      _roleResolved = true;
      _roleLoading = false;
      notifyListeners();
    }
  }

  String _phoneAuthErrorMessage(FirebaseAuthException error) =>
      switch (error.code) {
        'invalid-phone-number' =>
          'Enter a valid mobile number with its country code.',
        'invalid-verification-code' => 'The OTP is incorrect. Try again.',
        'session-expired' =>
          'This OTP has expired. Request a new code and try again.',
        'user-disabled' => 'This account is inactive. Contact an administrator.',
        'too-many-requests' =>
          'Too many OTP requests. Wait a while before trying again.',
        'quota-exceeded' =>
          'SMS verification is temporarily unavailable. Try again later.',
        _ => error.message ?? 'Phone verification failed. Please try again.',
      };

  Future<bool> sendLoginOtp(String phoneNumber) async {
    final service = _safeService;
    if (service == null) {
      errorMessage = 'Firebase authentication is not available.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    _loginVerificationId = null;
    _loginPhoneNumber = phoneNumber;
    _previewSignedOut = false;
    notifyListeners();

    try {
      await service.sendPhoneOtp(
        phoneNumber: phoneNumber,
        onCodeSent: (verificationId) {
          _loginVerificationId = verificationId;
          notifyListeners();
        },
        onError: (error) => errorMessage = _phoneAuthErrorMessage(error),
        onAutoVerified: (credential) async {
          await service.signInWithPhoneCredential(credential);
          await _resolvePhoneLogin();
        },
      );
    } on FirebaseAuthException catch (error) {
      errorMessage ??= _phoneAuthErrorMessage(error);
    } catch (error) {
      _log('OTP request failed (${error.runtimeType}).');
      errorMessage ??= 'Unable to send an OTP. Please try again.';
    } finally {
      isLoading = false;
      notifyListeners();
    }
    return errorMessage == null;
  }

  Future<bool> verifyLoginOtp(String smsCode) async {
    final service = _safeService;
    if (service == null) {
      errorMessage = 'Firebase authentication is not available.';
      notifyListeners();
      return false;
    }

    final verificationId = _loginVerificationId;
    if (verificationId == null) {
      errorMessage = 'Request a new OTP before verifying your number.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      await service.verifyPhoneOtp(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      _loginVerificationId = null;
      return await _resolvePhoneLogin();
    } on FirebaseAuthException catch (error) {
      errorMessage = _phoneAuthErrorMessage(error);
      return false;
    } on FirebaseFunctionsException catch (error) {
      errorMessage = error.message ?? 'Unable to verify this account.';
      return false;
    } catch (error) {
      _log('OTP verification failed (${error.runtimeType}).');
      errorMessage = 'Unable to verify this account. Please try again.';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> _resolvePhoneLogin() async {
    final service = _safeService;
    if (service == null) return false;

    _previewSignedOut = false;
    await _loadRole();

    if (_role == UserRole.unknown && _roleLoadError == null) {
      try {
        _role = await service.bootstrapAdmin();
        _roleResolved = true;
      } on FirebaseFunctionsException catch (error) {
        if (error.code != 'permission-denied') rethrow;
      }
    }

    if (_role.isRestaurantUser) {
      errorMessage = null;
      return true;
    }

    if (_roleLoadError != null) {
      errorMessage =
          'Signed in, but unable to verify your account role. Check your connection and try again.';
      return false;
    }

    await service.signOut();
    _role = UserRole.unknown;
    errorMessage =
        'This mobile number is not authorized for the admin app. Ask your restaurant admin to create your account.';
    return false;
  }

  Future<void> sendReauthenticationOtp() async {
    final service = _safeService;
    if (service == null) {
      throw StateError('Firebase authentication is not available.');
    }

    final phoneNumber = service.currentUser?.phoneNumber;
    if (phoneNumber == null || phoneNumber.isEmpty) {
      throw FirebaseAuthException(
        code: 'missing-phone-number',
        message:
            'Add a verified mobile number to your admin account before continuing.',
      );
    }

    _reauthVerificationId = null;
    _reauthenticationVerified = false;
    errorMessage = null;
    try {
      await service.sendPhoneOtp(
        phoneNumber: phoneNumber,
        onCodeSent: (verificationId) {
          _reauthVerificationId = verificationId;
          notifyListeners();
        },
        onError: (error) => errorMessage = _phoneAuthErrorMessage(error),
        onAutoVerified: (credential) async {
          await service.reauthenticateCurrentUserWithCredential(credential);
          _reauthenticationVerified = true;
          notifyListeners();
        },
      );
    } on FirebaseAuthException catch (error) {
      errorMessage ??= _phoneAuthErrorMessage(error);
      rethrow;
    }
  }

  Future<void> reauthenticateCurrentUserWithOtp(String smsCode) async {
    final service = _safeService;
    if (service == null) {
      throw StateError('Firebase authentication is not available.');
    }
    if (_reauthenticationVerified) return;

    final verificationId = _reauthVerificationId;
    if (verificationId == null) {
      throw FirebaseAuthException(
        code: 'session-expired',
        message: 'Request a new OTP before confirming this change.',
      );
    }

    await service.reauthenticateCurrentUserWithCredential(
      PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      ),
    );
    _reauthVerificationId = null;
    _reauthenticationVerified = true;
  }

  Future<void> signOut() async {
    final service = _safeService;
    if (service == null) {
      _previewSignedOut = true;
    } else {
      await service.signOut();
    }
    _role = UserRole.unknown;
    _roleResolved = false;
    _loginVerificationId = null;
    _loginPhoneNumber = null;
    _reauthVerificationId = null;
    _reauthenticationVerified = false;
    notifyListeners();
  }

}

/// Riverpod provider wrapping [AuthProvider].
final authProvider = ChangeNotifierProvider<AuthProvider>(
  (ref) => AuthProvider(),
);
