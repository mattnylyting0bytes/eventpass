import 'package:eventpass/core/location.dart';

class FakeLocationProvider implements LocationProvider {
  FakeLocationProvider(this.reading, {this.throwOnRead = false});

  final LocationReading reading;
  final bool throwOnRead;
  int calls = 0;

  @override
  Future<LocationReading> currentPosition() async {
    calls++;
    if (throwOnRead) throw StateError('gps broke');
    return reading;
  }
}