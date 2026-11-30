import 'package:equatable/equatable.dart';

import '../../../core/result.dart';
import 'driver_profile.dart';

sealed class CodeRequestOutcome extends Equatable {
  const CodeRequestOutcome();

  @override
  List<Object?> get props => [];
}

final class CodeSent extends CodeRequestOutcome {
  const CodeSent({required this.verificationId, this.resendToken});

  final String verificationId;
  final int? resendToken;

  @override
  List<Object?> get props => [verificationId, resendToken];
}

/// Android read the SMS by itself and the user is already signed in.
final class AutoVerified extends CodeRequestOutcome {
  const AutoVerified();
}

abstract interface class DriverAuthRepository {
  /// [phone] is already normalised to +91XXXXXXXXXX.
  Future<Result<CodeRequestOutcome>> requestCode(String phone, {int? resendToken});

  Future<Result<void>> confirmCode({required String verificationId, required String code});

  /// Links the signed in phone number to a row in `drivers`. Signs out again
  /// if the number isn't a driver.
  Future<Result<DriverProfile>> linkDriver();

  /// The driver from a previous session, or null if nobody is signed in as one.
  Future<DriverProfile?> currentDriver();

  Future<void> signOut();
}
