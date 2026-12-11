import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fmap;
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:latlong2/latlong.dart' as ll;
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/theme.dart';

/// Displays a live Google Map with the event venue marker and shaded geofence
/// radius circle.
class GeofenceMapView extends StatefulWidget {
  const GeofenceMapView({
    super.key,
    required this.center,
    required this.radiusMeters,
    this.height = 220,
    this.onTap,
  });

  final LatLng center;
  final double radiusMeters;
  final double height;
  final void Function(LatLng point)? onTap;

  @override
  State<GeofenceMapView> createState() => _GeofenceMapViewState();
}

class _GeofenceMapViewState extends State<GeofenceMapView> {
  gmaps.GoogleMapController? _controller;
  final fmap.MapController _webController = fmap.MapController();
  bool _hasLocationPermission = false;

  @override
  void initState() {
    super.initState();
    _checkLocationPermission();
  }

  Future<void> _checkLocationPermission() async {
    try {
      final perm = await Geolocator.checkPermission();
      if (!mounted) return;
      final granted = perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse;
      if (granted != _hasLocationPermission) {
        setState(() => _hasLocationPermission = granted);
      }
    } catch (_) {
      // Tests or platforms without geolocator keep myLocationEnabled false.
    }
  }

  double _zoomForRadius(double meters) {
    if (meters <= 80) return 17.5;
    if (meters <= 200) return 16.5;
    if (meters <= 500) return 15.2;
    if (meters <= 1500) return 13.8;
    return 12.2;
  }

  @override
  void didUpdateWidget(GeofenceMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.center != widget.center ||
        oldWidget.radiusMeters != widget.radiusMeters) {
      final safeRadius = widget.radiusMeters > 0 ? widget.radiusMeters : 100.0;
      if (kIsWeb) {
        _webController.move(
          ll.LatLng(widget.center.latitude, widget.center.longitude),
          _zoomForRadius(safeRadius),
        );
      } else {
        _controller?.animateCamera(
          gmaps.CameraUpdate.newLatLngZoom(
            gmaps.LatLng(widget.center.latitude, widget.center.longitude),
            _zoomForRadius(safeRadius),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _webController.dispose();
    super.dispose();
  }

  Widget _buildWebMap(double safeRadius) {
    final center = ll.LatLng(
      widget.center.latitude,
      widget.center.longitude,
    );
    return fmap.FlutterMap(
      mapController: _webController,
      options: fmap.MapOptions(
        initialCenter: center,
        initialZoom: _zoomForRadius(safeRadius),
        onTap: widget.onTap == null
            ? null
            : (_, tapped) => widget.onTap!(
                  LatLng(tapped.latitude, tapped.longitude),
                ),
      ),
      children: [
        fmap.TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.eventpass_g5',
        ),
        fmap.CircleLayer(
          circles: [
            fmap.CircleMarker(
              point: center,
              radius: safeRadius,
              useRadiusInMeter: true,
              color: AppColors.primary.withValues(alpha: 0.22),
              borderColor: AppColors.primary,
              borderStrokeWidth: 2,
            ),
          ],
        ),
        fmap.MarkerLayer(
          markers: [
            fmap.Marker(
              point: center,
              width: 36,
              height: 36,
              child: const Icon(
                Icons.location_pin,
                color: AppColors.error,
                size: 36,
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final point = gmaps.LatLng(
      widget.center.latitude,
      widget.center.longitude,
    );
    final safeRadius = widget.radiusMeters > 0 ? widget.radiusMeters : 100.0;

    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            if (kIsWeb)
              _buildWebMap(safeRadius)
            else
              gmaps.GoogleMap(
              initialCameraPosition: gmaps.CameraPosition(
                target: point,
                zoom: _zoomForRadius(safeRadius),
              ),
              onMapCreated: (controller) => _controller = controller,
              onTap: widget.onTap == null
                  ? null
                  : (tapped) => widget.onTap!(
                        LatLng(tapped.latitude, tapped.longitude),
                      ),
              gestureRecognizers: {
                Factory<OneSequenceGestureRecognizer>(
                  () => EagerGestureRecognizer(),
                ),
              },
              myLocationEnabled: _hasLocationPermission,
              myLocationButtonEnabled: _hasLocationPermission,
              zoomControlsEnabled: true,
              circles: {
                gmaps.Circle(
                  circleId: const gmaps.CircleId('geofence'),
                  center: point,
                  radius: safeRadius,
                  fillColor: AppColors.primary.withValues(alpha: 0.22),
                  strokeColor: AppColors.primary,
                  strokeWidth: 2,
                ),
              },
              markers: {
                gmaps.Marker(
                  markerId: const gmaps.MarkerId('venue'),
                  position: point,
                ),
              },
            ),
            Positioned(
              top: 10,
              left: 10,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.navyBadge.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    widget.onTap != null
                        ? 'Tap map to set venue · ${safeRadius.toInt()} m'
                        : 'Geofence area · ${safeRadius.toInt()} m',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
