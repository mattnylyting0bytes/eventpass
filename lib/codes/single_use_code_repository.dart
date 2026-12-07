import 'package:eventpass/codes/single_use_code.dart';

class CodeNotFoundException implements Exception {
  const CodeNotFoundException();
}

class CodeAlreadyUsedException implements Exception {
  const CodeAlreadyUsedException();
}

abstract interface class SingleUseCodeRepository {
  Future<List<SingleUseCode>> generateBatch({
    required String eventId,
    required int count,
    required DateTime now,
  });

  Future<List<SingleUseCode>> listForEvent(String eventId);

  Future<void> redeem({
    required String eventId,
    required String code,
    required String studentEmail,
    required DateTime now,
  });
}
