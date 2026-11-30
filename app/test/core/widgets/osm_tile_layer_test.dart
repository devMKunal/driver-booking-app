import 'package:driver_booking/core/widgets/osm_tile_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('tiles banner explains the grey map and retries', (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MapTilesErrorBanner(onRetry: () => retries++)),
      ),
    );
    expect(find.textContaining("Map didn't load"), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });
}
