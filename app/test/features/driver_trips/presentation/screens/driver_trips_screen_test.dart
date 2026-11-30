import 'package:bloc_test/bloc_test.dart';
import 'package:driver_booking/app/theme.dart';
import 'package:driver_booking/core/domain/trip_status.dart';
import 'package:driver_booking/features/driver_auth/domain/driver_profile.dart';
import 'package:driver_booking/features/driver_auth/presentation/bloc/driver_auth_bloc.dart';
import 'package:driver_booking/features/driver_trips/domain/driver_trip.dart';
import 'package:driver_booking/features/driver_trips/presentation/bloc/driver_trips_bloc.dart';
import 'package:driver_booking/features/driver_trips/presentation/screens/driver_trips_screen.dart';
import 'package:driver_booking/features/location_sharing/presentation/bloc/location_sharing_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../trip_fixture.dart';

class MockDriverAuthBloc extends MockBloc<DriverAuthEvent, DriverAuthState> implements DriverAuthBloc {}

class MockDriverTripsBloc extends MockBloc<DriverTripsEvent, DriverTripsState> implements DriverTripsBloc {}

class MockLocationSharingBloc extends MockBloc<LocationSharingEvent, LocationSharingState>
    implements LocationSharingBloc {}

void main() {
  const ramesh = DriverProfile(id: 'drv_1', name: 'Ramesh', phone: '+919999900001', vehicleNumber: 'MH12 AB 1234');

  late MockDriverAuthBloc auth;
  late MockDriverTripsBloc trips;
  late MockLocationSharingBloc sharing;

  setUp(() {
    auth = MockDriverAuthBloc();
    trips = MockDriverTripsBloc();
    sharing = MockLocationSharingBloc();
    when(() => auth.state).thenReturn(const DriverAuthState(status: DriverAuthStatus.signedIn, driver: ramesh));
    when(() => sharing.state).thenReturn(const LocationSharingState());
  });

  Future<void> pump(WidgetTester tester, List<DriverTrip> list) {
    when(() => trips.state).thenReturn(DriverTripsState(view: DriverTripsView.ready, driverId: 'drv_1', trips: list));
    return tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<DriverAuthBloc>.value(value: auth),
          BlocProvider<DriverTripsBloc>.value(value: trips),
          BlocProvider<LocationSharingBloc>.value(value: sharing),
        ],
        child: MaterialApp(theme: buildTheme(), home: const DriverTripsScreen()),
      ),
    );
  }

  bool canPop(WidgetTester tester) {
    final scope = find.descendant(
      of: find.byType(DriverTripsScreen),
      matching: find.byWidgetPredicate((w) => w is PopScope),
    );
    return (tester.widget(scope) as PopScope).canPop;
  }

  testWidgets('system back during a trip keeps the app open and says why', (tester) async {
    await pump(tester, [trip('t1', TripStatus.onTheWay)]);
    expect(canPop(tester), isFalse);

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(find.byType(DriverTripsScreen), findsOneWidget);
    expect(find.textContaining('keep sharing your location'), findsOneWidget);
  });

  testWidgets('back works as usual with no trip on', (tester) async {
    await pump(tester, [trip('t1', TripStatus.driverAssigned)]);
    expect(canPop(tester), isTrue);
  });
}
