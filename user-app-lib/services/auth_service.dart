import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'notification_service.dart';

/// Handles Firebase Authentication using Phone OTP and Google Sign-In.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<void> sendOtp({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(FirebaseAuthException e) onError,
    required void Function(PhoneAuthCredential credential) onAutoVerified,
  }) async {
    final result = Completer<void>();

    void completeSuccessfully() {
      if (!result.isCompleted) result.complete();
    }

    void completeWithError(FirebaseAuthException error) {
      if (!result.isCompleted) result.completeError(error);
    }

    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (credential) {
        onAutoVerified(credential);
        completeSuccessfully();
      },
      verificationFailed: (error) {
        onError(error);
        completeWithError(error);
      },
      codeSent: (verificationId, resendToken) {
        onCodeSent(verificationId);
        completeSuccessfully();
      },
      // Auto-retrieval ending does not expire the verification session. The
      // ID delivered by codeSent remains valid for manual OTP entry.
      codeAutoRetrievalTimeout: (_) {},
    );

    await result.future;
  }

  Future<UserCredential> verifyOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );

    return _auth.signInWithCredential(credential);
  }

  Future<UserCredential?> signInWithGoogle() async {
    final googleUser = await _googleSignIn.signIn();

    if (googleUser == null) {
      return null;
    }

    final googleAuth = await googleUser.authentication;

    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    return _auth.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    await NotificationService.instance.unregisterCurrentDevice();
    await _auth.signOut();
    await _googleSignIn.signOut();
  }
}
