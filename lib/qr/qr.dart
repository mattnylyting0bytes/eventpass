import 'dart:convert';
import 'dart:math';

final RegExp _tokenPattern = RegExp(r'^[A-Za-z0-9_-]{22}$');
bool isValidQrToken(String token) => _tokenPattern.hasMatch(token);

/// 16 random bytes as 22 URL-safe characters. Defaults to a secure generator.
String generateQrToken([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  return base64UrlEncode(bytes).replaceAll('=', '');
}

bool isValidEventId(String id) =>
    id.trim().isNotEmpty && !id.contains(':') && !id.contains('/');

class QrPayload {
  const QrPayload({required this.eventId, required this.token});
  final String eventId;
  final String token;
}

String buildQrPayload({required String eventId, required String token}) {
  if (!isValidEventId(eventId)) {
    throw ArgumentError.value(eventId, 'eventId', 'Must be non-blank, without ":" or "/"');
  }
  if (!_tokenPattern.hasMatch(token)) {
    throw ArgumentError('token is malformed');
  }
  return 'eventpass:1:$eventId:$token';
}

/// Returns null for anything that is not a valid EventPass QR (scanned text is untrusted).
QrPayload? parseQrPayload(String raw) {
  final parts = raw.trim().split(':');
  if (parts.length != 4 || parts[0] != 'eventpass' || parts[1] != '1') return null;
  final eventId = parts[2];
  final token = parts[3];
  if (!isValidEventId(eventId) || !_tokenPattern.hasMatch(token)) return null;
  return QrPayload(eventId: eventId, token: token);
}

class QrToken {
  const QrToken({required this.value, required this.issuedAt});
  final String value;
  final DateTime issuedAt;
}

class QrWindow {
  const QrWindow({required this.current, this.previous});
  final QrToken current;
  final QrToken? previous;
}

class QrRotator {
  QrRotator({Random? random}) : _random = random ?? Random.secure();

  final Random _random;
  QrWindow? _window;

  QrWindow rotate(DateTime now) {
    final next = QrWindow(
      current: QrToken(value: generateQrToken(_random), issuedAt: now),
      previous: _window?.current,
    );
    _window = next;
    return next;
  }
}