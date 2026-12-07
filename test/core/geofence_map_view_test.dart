import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/widgets/geofence_map_view.dart';

void main() {
  testWidgets('GeofenceMapView renders GoogleMap with geofence circle and venue marker', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: GeofenceMapView(
          center: LatLng(8.4857, 124.6565),
          radiusMeters: 250,
        ),
      ),
    ));

    final map = tester.widget<gmaps.GoogleMap>(find.byType(gmaps.GoogleMap));
    expect(map.circles.single.radius, 250);
    expect(map.markers.single.position.latitude, 8.4857);
    expect(find.text('Geofence area · 250 m'), findsOneWidget);
  });
}
