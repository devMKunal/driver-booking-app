import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../core/error/failure.dart';
import '../../../core/result.dart';
import '../domain/driver_auth_repository.dart';
import '../domain/driver_profile.dart';
import 'driver_dto.dart';

class FirebaseDriverAuthRepository implements DriverAuthRepository {
  FirebaseDriverAuthRepository(this._auth, this._functions, this._firestore);

  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;
  final FirebaseFirestore _firestore;

  @override
  Future<Result<CodeRequestOutcome>> requestCode(String phone, {int? resendToken}) async {
    final completer = Completer<Result<CodeRequestOutcome>>();
    void finish(Result<CodeRequestOutcome> result) {
      if (!completer.isCompleted) completer.complete(result);
    }

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phone,
        forceResendingToken: resendToken,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (credential) async {
          // Auto retrieval can also fire after codeSent while the user is
          // typing. By then the screen is waiting for the code, so ignore it.
          if (completer.isCompleted) return;
          try {
            await _auth.signInWithCredential(credential);
            finish(const Ok(AutoVerified()));
          } on FirebaseAuthException catch (e) {
            finish(Err(_authFailure('auto sign-in', e)));
          }
        },
        verificationFailed: (e) => finish(Err(_authFailure('verifyPhoneNumber', e))),
        codeSent: (verificationId, token) => finish(Ok(CodeSent(verificationId: verificationId, resendToken: token))),
        codeAutoRetrievalTimeout: (_) {},
      );
    } on FirebaseAuthException catch (e) {
      finish(Err(_authFailure('verifyPhoneNumber', e)));
    } catch (e) {
      _log('verifyPhoneNumber', e);
      finish(Err(ServerFailure("Couldn't send the code: $e")));
    }
    return completer.future.timeout(
      const Duration(seconds: 45),
      onTimeout: () => const Err(NetworkFailure("Didn't hear back from Firebase. Try again.")),
    );
  }

  @override
  Future<Result<void>> confirmCode({required String verificationId, required String code}) async {
    try {
      final credential = PhoneAuthProvider.credential(verificationId: verificationId, smsCode: code);
      await _auth.signInWithCredential(credential);
      return const Ok(null);
    } on FirebaseAuthException catch (e) {
      return Err(_authFailure('signInWithCredential', e));
    } catch (e) {
      _log('signInWithCredential', e);
      return Err(ServerFailure("Couldn't check the code: $e"));
    }
  }

  @override
  Future<Result<DriverProfile>> linkDriver() async {
    final user = _auth.currentUser;
    if (user == null) return const Err(PermissionFailure('Sign in again.'));
    final DriverProfile profile;
    try {
      final callable = _functions.httpsCallable(
        'linkDriver',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
      );
      final result = await callable.call<Object?>();
      profile = driverProfileFromLinkResult(result.data);
    } on FirebaseFunctionsException catch (e) {
      _log('linkDriver', e);
      await _auth.signOut();
      // The backend's own message says what went wrong ("isn't registered as
      // a driver", "sign in with a phone number"), so show that, with the code
      // for anything unexpected.
      final message = e.message?.trim();
      return Err(switch (e.code) {
        'permission-denied' => PermissionFailure(message ?? "This number isn't registered as a driver."),
        'unavailable' || 'deadline-exceeded' => const NetworkFailure(),
        _ => ServerFailure('Signed in, but linkDriver failed (${e.code}): ${message ?? 'no message'}'),
      });
    } on FormatException catch (e) {
      _log('linkDriver reply', e);
      await _auth.signOut();
      return Err(ServerFailure("Couldn't read the driver profile: ${e.message}"));
    } catch (e) {
      _log('linkDriver', e);
      await _auth.signOut();
      return Err(ServerFailure('Signed in, but linkDriver failed: $e'));
    }

    try {
      // The driverId claim is only in a fresh token. Without this the
      // My Trips query fails the rules check.
      await user.getIdToken(true);
      return Ok(profile);
    } catch (e) {
      _log('getIdToken(true)', e);
      await _auth.signOut();
      return Err(ServerFailure("Linked, but couldn't refresh the sign-in token: ${_describe(e)}"));
    }
  }

  @override
  Future<DriverProfile?> currentDriver() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    try {
      final token = await user.getIdTokenResult();
      final driverId = token.claims?['driverId'];
      if (driverId is! String) {
        // Signed in but never linked, e.g. the app died between OTP and linkDriver.
        await _auth.signOut();
        return null;
      }
      return await _profile(driverId, user.phoneNumber);
    } on Exception {
      return null;
    }
  }

  Future<DriverProfile> _profile(String driverId, String? phone) async {
    try {
      // On a cold start with a weak network this get can take far longer than
      // main() waits, and the driver lands on the sign-in screen meanwhile.
      final snap = await _firestore.collection('drivers').doc(driverId).get().timeout(const Duration(seconds: 3));
      return driverProfileFromJson(driverId, snap.data());
    } on Exception {
      // The name is only for the app bar, not worth blocking the trips list on.
      return DriverProfile(id: driverId, name: '', phone: phone ?? '', vehicleNumber: '');
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  // Shows up in `flutter run` / logcat, so a failed sign-in on a device
  // says why without a debugger.
  void _log(String step, Object e) => debugPrint('[driver_auth] $step failed: ${_describe(e)}');

  String _describe(Object e) => switch (e) {
    FirebaseFunctionsException() => '${e.code}: ${e.message} ${e.details ?? ''}'.trim(),
    FirebaseException() => '${e.code}: ${e.message}',
    _ => e.toString(),
  };

  Failure _authFailure(String step, FirebaseAuthException e) {
    _log(step, e);
    return switch (e.code) {
      'invalid-phone-number' => const ValidationFailure({}, "That phone number doesn't look right."),
      'invalid-verification-code' => const ValidationFailure({}, "That code didn't match. Check it and try again."),
      'session-expired' || 'code-expired' => const ConflictFailure('The code expired. Ask for a new one.'),
      'too-many-requests' || 'quota-exceeded' => const ConflictFailure('Too many tries. Wait a bit and try again.'),
      'network-request-failed' => const NetworkFailure(),
      // Usually a missing SHA fingerprint in the Firebase console.
      'app-not-authorized' || 'missing-client-identifier' || 'invalid-app-credential' => const ServerFailure(
        "This build isn't allowed to use phone sign-in yet. Check the SHA keys in Firebase.",
      ),
      _ => ServerFailure('Sign-in failed (${e.code}): ${e.message ?? 'no message'}'),
    };
  }
}
