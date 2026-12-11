import 'dart:typed_data';

import 'package:flutter/widgets.dart';

/// Stub used on non-web platforms (Android/iOS use native ImagePicker camera).
Future<Uint8List?> capturePhotoWithWebCamera(BuildContext context) {
  throw UnsupportedError('Web camera capture is only supported on Web.');
}
