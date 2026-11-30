import 'package:bloc_test/bloc_test.dart';
import 'package:driver_booking/core/error/failure.dart';
import 'package:driver_booking/core/result.dart';
import 'package:driver_booking/features/driver_auth/domain/driver_auth_repository.dart';
import 'package:driver_booking/features/driver_auth/domain/driver_profile.dart';
import 'package:driver_booking/features/driver_auth/presentation/bloc/driver_auth_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockDriverAuthRepository extends Mock implements DriverAuthRepository {}

void main() {
  const phone = '+919999900001';
  const ramesh = DriverProfile(id: 'drv_1', name: 'Ramesh', phone: phone, vehicleNumber: 'MH12 AB 1234');
  const codeSentState = DriverAuthState(status: DriverAuthStatus.codeSent, phone: phone, verificationId: 'v1');

  late MockDriverAuthRepository repository;

  setUp(() {
    repository = MockDriverAuthRepository();
    when(() => repository.requestCode(phone, resendToken: any(named: 'resendToken')))
        .thenAnswer((_) async => const Ok(CodeSent(verificationId: 'v1')));
    when(() => repository.confirmCode(verificationId: 'v1', code: '123456')).thenAnswer((_) async => const Ok(null));
  });

  blocTest<DriverAuthBloc, DriverAuthState>(
    'a bad number never reaches Firebase',
    build: () => DriverAuthBloc(repository),
    seed: () => const DriverAuthState(status: DriverAuthStatus.signedOut),
    act: (bloc) => bloc.add(const DriverPhoneSubmitted('12345')),
    expect: () => [
      const DriverAuthState(status: DriverAuthStatus.signedOut, error: 'Enter a valid 10 digit mobile number'),
    ],
    verify: (_) => verifyNever(() => repository.requestCode(any(), resendToken: any(named: 'resendToken'))),
  );

  blocTest<DriverAuthBloc, DriverAuthState>(
    'a 10 digit number is sent as +91 and moves to the code step',
    build: () => DriverAuthBloc(repository),
    seed: () => const DriverAuthState(status: DriverAuthStatus.signedOut),
    act: (bloc) => bloc.add(const DriverPhoneSubmitted('99999 00001')),
    expect: () => [const DriverAuthState(status: DriverAuthStatus.signedOut, busy: true, phone: phone), codeSentState],
  );

  blocTest<DriverAuthBloc, DriverAuthState>(
    'the right code links the driver and signs in',
    build: () => DriverAuthBloc(repository),
    setUp: () => when(() => repository.linkDriver()).thenAnswer((_) async => const Ok(ramesh)),
    seed: () => codeSentState,
    act: (bloc) => bloc.add(const DriverCodeSubmitted('123456')),
    expect: () => [
      codeSentState.copyWith(busy: true),
      const DriverAuthState(status: DriverAuthStatus.signedIn, phone: phone, driver: ramesh),
    ],
  );

  blocTest<DriverAuthBloc, DriverAuthState>(
    'a number that is not in drivers ends up signed out with the reason',
    build: () => DriverAuthBloc(repository),
    setUp: () =>
        when(() => repository.linkDriver())
            .thenAnswer((_) async => const Err(PermissionFailure("This number isn't registered as a driver."))),
    seed: () => codeSentState,
    act: (bloc) => bloc.add(const DriverCodeSubmitted('123456')),
    skip: 1,
    expect: () => [
      const DriverAuthState(
        status: DriverAuthStatus.signedOut,
        phone: phone,
        error: "This number isn't registered as a driver.",
      ),
    ],
  );

  blocTest<DriverAuthBloc, DriverAuthState>(
    'a wrong code keeps the code step open',
    build: () => DriverAuthBloc(repository),
    setUp: () =>
        when(() => repository.confirmCode(verificationId: 'v1', code: '000000'))
            .thenAnswer((_) async => const Err(ValidationFailure({}, "That code didn't match."))),
    seed: () => codeSentState,
    act: (bloc) => bloc.add(const DriverCodeSubmitted('000000')),
    skip: 1,
    expect: () => [codeSentState.copyWith(error: "That code didn't match.")],
    verify: (_) => verifyNever(() => repository.linkDriver()),
  );

  blocTest<DriverAuthBloc, DriverAuthState>(
    'picks up a saved driver session on launch',
    build: () => DriverAuthBloc(repository),
    setUp: () => when(() => repository.currentDriver()).thenAnswer((_) async => ramesh),
    act: (bloc) => bloc.add(const DriverAuthCheckRequested()),
    expect: () => [const DriverAuthState(status: DriverAuthStatus.signedIn, driver: ramesh)],
  );
}
