import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:eventpass/codes/single_use_code.dart';
import 'package:eventpass/codes/single_use_code_repository.dart';
import 'package:eventpass/core/firestore_ids.dart';

class FirestoreSingleUseCodeRepository implements SingleUseCodeRepository {
  FirestoreSingleUseCodeRepository(this._db, {this.random});

  final FirebaseFirestore _db;
  final Random? random;

  String _docId(String eventId, String code) {
    validateDocId(eventId, 'eventId');
    validateDocId(code, 'code');
    return '${eventId}_$code';
  }

  Object? _convert(Object? value) =>
      value is Timestamp ? value.toDate().toUtc() : value;

  @override
  Future<List<SingleUseCode>> generateBatch({
    required String eventId,
    required int count,
    required DateTime now,
  }) async {
    validateDocId(eventId, 'eventId');
    if (count <= 0 || count > 200) {
      throw ArgumentError.value(count, 'count', 'Must be between 1 and 200');
    }
    final batch = _db.batch();
    final created = <SingleUseCode>[];
    final seen = <String>{};
    while (created.length < count) {
      final code = generateSingleUseCodeString(random);
      if (!seen.add(code)) continue;
      final item = SingleUseCode(
        code: code,
        eventId: eventId,
        createdAt: now,
      );
      final ref = _db.collection('singleUseCodes').doc(_docId(eventId, code));
      batch.set(ref, {
        'code': code,
        'eventId': eventId,
        'createdAt': Timestamp.fromDate(now),
      });
      created.add(item);
    }
    await batch.commit();
    return created;
  }

  @override
  Future<List<SingleUseCode>> listForEvent(String eventId) async {
    validateDocId(eventId, 'eventId');
    final snap = await _db
        .collection('singleUseCodes')
        .where('eventId', isEqualTo: eventId)
        .get();
    final list = <SingleUseCode>[];
    for (final doc in snap.docs) {
      final data = doc.data();
      try {
        list.add(SingleUseCode.fromMap({
          for (final entry in data.entries) entry.key: _convert(entry.value),
        }));
      } on FormatException catch (e) {
        debugPrint('Skipped code slip "${doc.id}": ${e.message}');
      }
    }
    list.sort((a, b) => a.code.compareTo(b.code));
    return list;
  }

  @override
  Future<void> redeem({
    required String eventId,
    required String code,
    required String studentEmail,
    required DateTime now,
  }) async {
    final normalized = normalizeSingleUseCode(code);
    if (!isValidSingleUseCode(normalized)) {
      throw const CodeNotFoundException();
    }
    final ref =
        _db.collection('singleUseCodes').doc(_docId(eventId, normalized));
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (!snap.exists || data == null) {
        throw const CodeNotFoundException();
      }
      if (data['usedAt'] != null) {
        throw const CodeAlreadyUsedException();
      }
      tx.update(ref, {
        'usedByEmail': studentEmail,
        'usedAt': Timestamp.fromDate(now),
      });
    });
  }
}
