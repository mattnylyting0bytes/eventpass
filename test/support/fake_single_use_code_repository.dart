import 'dart:math';

import 'package:eventpass/codes/single_use_code.dart';
import 'package:eventpass/codes/single_use_code_repository.dart';

class FakeSingleUseCodeRepository implements SingleUseCodeRepository {
  FakeSingleUseCodeRepository({Random? random}) : _random = random ?? Random(1);

  final Random _random;
  final Map<String, SingleUseCode> _codes = {};

  String _key(String eventId, String code) => '${eventId}_$code';

  void seed(SingleUseCode code) {
    _codes[_key(code.eventId, code.code)] = code;
  }

  @override
  Future<List<SingleUseCode>> generateBatch({
    required String eventId,
    required int count,
    required DateTime now,
  }) async {
    final created = <SingleUseCode>[];
    while (created.length < count) {
      final code = generateSingleUseCodeString(_random);
      final k = _key(eventId, code);
      if (_codes.containsKey(k)) continue;
      final item = SingleUseCode(code: code, eventId: eventId, createdAt: now);
      _codes[k] = item;
      created.add(item);
    }
    return created;
  }

  @override
  Future<List<SingleUseCode>> listForEvent(String eventId) async => _codes.values
      .where((c) => c.eventId == eventId)
      .toList()
    ..sort((a, b) => a.code.compareTo(b.code));

  @override
  Future<void> redeem({
    required String eventId,
    required String code,
    required String studentEmail,
    required DateTime now,
  }) async {
    final normalized = normalizeSingleUseCode(code);
    final k = _key(eventId, normalized);
    final existing = _codes[k];
    if (existing == null) throw const CodeNotFoundException();
    if (existing.isUsed) throw const CodeAlreadyUsedException();
    _codes[k] = SingleUseCode(
      code: existing.code,
      eventId: existing.eventId,
      createdAt: existing.createdAt,
      usedByEmail: studentEmail,
      usedAt: now,
    );
  }
}
