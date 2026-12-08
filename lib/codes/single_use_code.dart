import 'dart:math';

const int singleUseCodeLength = 8;
const String singleUseCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

String normalizeSingleUseCode(String raw) => raw.trim().toUpperCase();

bool isValidSingleUseCode(String raw) {
  final code = normalizeSingleUseCode(raw);
  if (code.length != singleUseCodeLength) return false;
  for (var i = 0; i < code.length; i++) {
    if (!singleUseCodeAlphabet.contains(code[i])) return false;
  }
  return true;
}

String generateSingleUseCodeString([Random? random]) {
  final rng = random ?? Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < singleUseCodeLength; i++) {
    buffer.write(
      singleUseCodeAlphabet[rng.nextInt(singleUseCodeAlphabet.length)],
    );
  }
  return buffer.toString();
}

class SingleUseCode {
  const SingleUseCode({
    required this.code,
    required this.eventId,
    required this.createdAt,
    this.usedByEmail,
    this.usedAt,
  });

  final String code;
  final String eventId;
  final DateTime createdAt;
  final String? usedByEmail;
  final DateTime? usedAt;

  bool get isUsed => usedAt != null;

  factory SingleUseCode.fromMap(Map<String, Object?> map) {
    final code = _text(map, 'code');
    final eventId = _text(map, 'eventId');
    final createdAt = _field<DateTime>(map, 'createdAt');
    final rawUsedBy = map['usedByEmail'];
    final usedByEmail = switch (rawUsedBy) {
      null => null,
      String s => s,
      _ => throw FormatException(
          'Field "usedByEmail" must be String, got ${rawUsedBy.runtimeType}',
        ),
    };
    final rawUsedAt = map['usedAt'];
    final usedAt = switch (rawUsedAt) {
      null => null,
      DateTime d => d,
      _ => throw FormatException(
          'Field "usedAt" must be DateTime, got ${rawUsedAt.runtimeType}',
        ),
    };
    return SingleUseCode(
      code: code,
      eventId: eventId,
      createdAt: createdAt,
      usedByEmail: usedByEmail,
      usedAt: usedAt,
    );
  }
}

String _text(Map<String, Object?> map, String key) {
  final value = _field<String>(map, key);
  if (value.trim().isEmpty) {
    throw FormatException('Field "$key" must not be blank');
  }
  return value;
}

T _field<T>(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! T) {
    throw FormatException('Field "$key" must be $T, got ${value.runtimeType}');
  }
  return value;
}
