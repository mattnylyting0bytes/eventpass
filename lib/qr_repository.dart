import 'qr.dart';

abstract interface class QrTokenRepository {
  Future<void> publish({required String eventId, required QrWindow window});
}