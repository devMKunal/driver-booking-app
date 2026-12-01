import 'dart:async';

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

  group('change number', () {
    const other = '+919999900002';

    setUp(() {
      when(() => repository.requestCode(phone, resendToken: any(named: 'resendToken')))
          .thenAnswer((_) async => const Ok(CodeSent(verificationId: 'v1', resendToken: 7)));
      when(() => repository.requestCode(other, resendToken: any(named: 'resendToken')))
          .thenAnswer((_) async => const Ok(CodeSent(verificationId: 'v2', resendToken: 8)));
    });

    Future<void> changeNumberTo(DriverAuthBloc bloc, String number) async {
      bloc.add(const DriverPhoneSubmitted('9999900001'));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const DriverPhoneEditRequested());
      await Future<void>.delayed(Duration.zero);
      bloc.add(DriverPhoneSubmitted(number));
      await Future<void>.delayed(Duration.zero);
    }

    blocTest<DriverAuthBloc, DriverAuthState>(
      'the same number again forces a resend, or Firebase never answers',
      build: () => DriverAuthBloc(repository),
      seed: () => const DriverAuthState(status: DriverAuthStatus.signedOut),
      act: (bloc) => changeNumberTo(bloc, '9999900001'),
      verify: (bloc) {
        verify(() => repository.requestCode(phone)).called(1);
        verify(() => repository.requestCode(phone, resendToken: 7)).called(1);
        expect(bloc.state.status, DriverAuthStatus.codeSent);
      },
    );

    blocTest<DriverAuthBloc, DriverAuthState>(
      'a different number starts a fresh verification',
      build: () => DriverAuthBloc(repository),
      seed: () => const DriverAuthState(status: DriverAuthStatus.signedOut),
      act: (bloc) => changeNumberTo(bloc, '9999900002'),
      verify: (bloc) {
        verify(() => repository.requestCode(other)).called(1);
        expect(bloc.state.verificationId, 'v2');
      },
    );
  });

  group('leaving sign-in', () {
    late Completer<Result<CodeRequestOutcome>> pending;

    setUp(() {
      pending = Completer();
      when(() => repository.requestCode(phone, resendToken: any(named: 'resendToken')))
          .thenAnswer((_) => pending.future);
    });

    blocTest<DriverAuthBloc, DriverAuthState>(
      'drops the running request and ignores its late answer',
      build: () => DriverAuthBloc(repository),
      seed: () => const DriverAuthState(status: DriverAuthStatus.signedOut),
      act: (bloc) async {
        bloc.add(const DriverPhoneSubmitted('9999900001'));
        await Future<void>.delayed(Duration.zero);
        bloc.add(const DriverSignInLeft());
        await Future<void>.delayed(Duration.zero);
        pending.complete(const Ok(CodeSent(verificationId: 'late')));
      },
      expect: () => [
        const DriverAuthState(status: DriverAuthStatus.signedOut, busy: true, phone: phone),
        const DriverAuthState(status: DriverAuthStatus.signedOut),
      ],
    );

    blocTest<DriverAuthBloc, DriverAuthState>(
      'keeps a signed in driver signed in',
      build: () => DriverAuthBloc(repository),
      seed: () => const DriverAuthState(status: DriverAuthStatus.signedIn, driver: ramesh),
      act: (bloc) => bloc.add(const DriverSignInLeft()),
      expect: () => <DriverAuthState>[],
    );
  });
}
