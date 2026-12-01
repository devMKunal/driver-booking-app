import 'package:bloc_test/bloc_test.dart';
import 'package:driver_booking/app/theme.dart';
import 'package:driver_booking/features/driver_auth/presentation/bloc/driver_auth_bloc.dart';
import 'package:driver_booking/features/driver_auth/presentation/screens/driver_sign_in_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class MockDriverAuthBloc extends MockBloc<DriverAuthEvent, DriverAuthState> implements DriverAuthBloc {}

void main() {
  late MockDriverAuthBloc auth;

  setUp(() => auth = MockDriverAuthBloc());

  Future<void> pump(WidgetTester tester, DriverAuthState state) {
    when(() => auth.state).thenReturn(state);
    return tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: BlocProvider<DriverAuthBloc>.value(value: auth, child: const DriverSignInScreen()),
      ),
    );
  }

  testWidgets('shows a loader, not the phone form, while the saved session is checked', (tester) async {
    await pump(tester, const DriverAuthState());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('shows the phone form once the driver is known to be signed out', (tester) async {
    await pump(tester, const DriverAuthState(status: DriverAuthStatus.signedOut));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('tells the bloc when the driver leaves the screen', (tester) async {
    await pump(tester, const DriverAuthState(status: DriverAuthStatus.signedOut, busy: true));
    await tester.pumpWidget(const SizedBox());
    verify(() => auth.add(const DriverSignInLeft())).called(1);
  });
}
