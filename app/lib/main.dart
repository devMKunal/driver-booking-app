import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/di.dart';
import 'app/router.dart';
import 'features/driver_auth/presentation/bloc/driver_auth_bloc.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  setupDependencies();

  // A driver who was signed in goes straight back to My Trips. That's also
  // what restarts location sharing if the app was killed mid-trip.
  final auth = sl<DriverAuthBloc>()..add(const DriverAuthCheckRequested());
  final session = await auth.stream
      .firstWhere((state) => state.status != DriverAuthStatus.checking)
      .timeout(const Duration(seconds: 5), onTimeout: () => auth.state);

  runApp(DriverBookingApp(initialLocation: session.isSignedIn ? Routes.driverTrips : Routes.home));
}
