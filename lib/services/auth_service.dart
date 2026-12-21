import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../models/user_role.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  void _log(String message) {
    if (kDebugMode) debugPrint('[AuthService] $message');
  }

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Stream<bool> watchManagedAccountDisabled(String uid) {
    return FirebaseFirestore.instance
        .collection('staff_profiles')
        .doc(uid)
        .snapshots()
        .map((snapshot) => snapshot.data()?['disabled'] == true);
  }

  Future<void> sendPhoneOtp({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(FirebaseAuthException error) onError,
    required Future<void> Function(PhoneAuthCredential credential)
        onAutoVerified,
  }) async {
    void reportError(FirebaseAuthException error) {
      _log(
        'Phone verification failed (code: ${error.code}, '
        'message: ${error.message ?? '-'}).',
      );
      onError(error);
    }

    if (kIsWeb) {
      try {
        final confirmation = await _auth.signInWithPhoneNumber(phoneNumber);
        onCodeSent(confirmation.verificationId);
      } on FirebaseAuthException catch (error) {
        reportError(error);
        rethrow;
      }
      return;
    }

    final result = Completer<void>();

    void completeSuccessfully() {
      if (!result.isCompleted) result.complete();
    }

    void completeWithError(FirebaseAuthException error) {
      reportError(error);
      if (!result.isCompleted) result.completeError(error);
    }

    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (credential) async {
        try {
          await onAutoVerified(credential);
          completeSuccessfully();
        } catch (error, stackTrace) {
          if (!result.isCompleted) result.completeError(error, stackTrace);
        }
      },
      verificationFailed: completeWithError,
      codeSent: (verificationId, _) {
        onCodeSent(verificationId);
        completeSuccessfully();
      },
      codeAutoRetrievalTimeout: (_) {},
    );

    await result.future;
  }

  Future<UserCredential> signInWithPhoneCredential(
    PhoneAuthCredential credential,
  ) {
    return _auth.signInWithCredential(credential);
  }

  Future<UserCredential> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
  }) {
    return signInWithPhoneCredential(
      PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      ),
    );
  }

  Future<void> reauthenticateCurrentUserWithCredential(
    PhoneAuthCredential credential,
  ) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'invalid-user-token',
        message: 'A signed-in account is required.',
      );
    }

    _log('Current user reauthentication started.');
    try {
      await user.reauthenticateWithCredential(credential);
      await user.getIdToken(true);
      _log('Current user reauthentication completed.');
    } on FirebaseAuthException catch (error) {
      _log('Current user reauthentication failed (code: ${error.code}).');
      rethrow;
    } catch (error) {
      _log(
        'Current user reauthentication failed unexpectedly (${error.runtimeType}).',
      );
      rethrow;
    }
  }

  Future<void> signOut() async {
    _log('Firebase sign-out started.');
    try {
      await _auth.signOut();
      _log('Firebase sign-out completed.');
    } on FirebaseAuthException catch (error) {
      _log('Firebase sign-out failed (code: ${error.code}).');
      rethrow;
    } catch (error) {
      _log('Firebase sign-out failed (${error.runtimeType}).');
      rethrow;
    }
  }

  Future<UserRole> bootstrapAdmin() async {
    final user = _auth.currentUser;
    if (user == null) {
      _log('bootstrapAdmin skipped: no signed-in user.');
      return UserRole.unknown;
    }

    _log('Calling bootstrapAdmin in us-central1.');
    try {
      await FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('bootstrapAdmin')
          .call<void>();
      _log('bootstrapAdmin callable succeeded; refreshing ID token.');
      await user.getIdToken(true);
      _log('ID token refresh after bootstrapAdmin completed.');
      return fetchRole(forceRefresh: true);
    } on FirebaseFunctionsException catch (error) {
      _log('bootstrapAdmin callable failed (code: ${error.code}).');
      rethrow;
    } on FirebaseAuthException catch (error) {
      _log('Post-bootstrap token refresh failed (code: ${error.code}).');
      rethrow;
    } catch (error) {
      _log('bootstrapAdmin flow failed unexpectedly (${error.runtimeType}).');
      rethrow;
    }
  }

  /// Reads `role` custom claim. Pass [forceRefresh] after an admin changes role.
  Future<UserRole> fetchRole({bool forceRefresh = false}) async {
    final user = _auth.currentUser;
    if (user == null) {
      _log('Role claim lookup skipped: no signed-in user.');
      return UserRole.unknown;
    }

    _log('Role claim lookup started (forceRefresh: $forceRefresh).');
    try {
      final token = await user.getIdTokenResult(forceRefresh);
      final role = UserRole.fromClaim(token.claims?['role']);
      _log('Role claim lookup completed (role: ${role.name}).');
      return role;
    } on FirebaseAuthException catch (error) {
      _log('Role claim lookup failed (code: ${error.code}).');
      rethrow;
    } catch (error) {
      _log('Role claim lookup failed unexpectedly (${error.runtimeType}).');
      rethrow;
    }
  }

  /// Reloads user + forces a new ID token (picks up new claims).
  Future<UserRole> refreshRole() async {
    final user = _auth.currentUser;
    if (user == null) {
      _log('Role refresh skipped: no signed-in user.');
      return UserRole.unknown;
    }

    _log('Refreshing Firebase user and role claims.');
    try {
      await user.reload();
      return await fetchRole(forceRefresh: true);
    } on FirebaseAuthException catch (error) {
      _log('User or role refresh failed (Auth code: ${error.code}).');
      rethrow;
    } catch (error) {
      _log('User or role refresh failed (${error.runtimeType}).');
      rethrow;
    }
  }
}
