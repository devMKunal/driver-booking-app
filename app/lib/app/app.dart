import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'theme.dart';

class DriverBookingApp extends StatefulWidget {
  const DriverBookingApp({super.key});

  @override
  State<DriverBookingApp> createState() => _DriverBookingAppState();
}

class _DriverBookingAppState extends State<DriverBookingApp> {
  final GoRouter _router = buildRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Driver Booking',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      routerConfig: _router,
    );
  }
}
