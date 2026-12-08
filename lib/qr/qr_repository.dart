import 'package:eventpass/qr/qr.dart';

abstract interface class QrTokenRepository {
  Future<void> publish({required String eventId, required QrWindow window});
}

/// Token fields only. The repository adds the server-set `rotatedAt`.
Map<String, Object?> qrWindowToData(QrWindow window) => {
      'current': window.current.value,
      if (window.previous != null) 'previous': window.previous!.value,
    };
