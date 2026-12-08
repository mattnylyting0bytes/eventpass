import 'package:eventpass/qr/qr.dart';
import 'package:eventpass/qr/qr_repository.dart';

class QrPublisher {
  QrPublisher({
    required this._repository,
    required this.eventId,
    QrRotator? rotator,
  }) : _rotator = rotator ?? QrRotator() {
    if (!isValidEventId(eventId)) {
      throw ArgumentError.value(eventId, 'eventId', 'Invalid event ID');
    }
  }

  final String eventId;
  final QrTokenRepository _repository;
  final QrRotator _rotator;

  /// Makes a new token and saves it. Failures are rethrown so the screen can show them.
  Future<QrWindow> rotateAndPublish(DateTime now) async {
    final window = _rotator.rotate(now);
    await _repository.publish(eventId: eventId, window: window);
    return window;
  }
}