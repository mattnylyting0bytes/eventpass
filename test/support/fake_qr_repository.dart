import 'package:eventpass/qr/qr.dart';
import 'package:eventpass/qr/qr_repository.dart';

class PublishedQr {
  const PublishedQr(this.eventId, this.window);
  final String eventId;
  final QrWindow window;
}

class FakeQrTokenRepository implements QrTokenRepository {
  FakeQrTokenRepository({this.fail = false});

  final bool fail;
  final List<PublishedQr> published = [];

  @override
  Future<void> publish({required String eventId, required QrWindow window}) async {
    if (fail) throw StateError('write failed');
    published.add(PublishedQr(eventId, window));
  }
}