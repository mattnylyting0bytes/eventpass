import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';

/// Source for picking a profile picture.
enum ProfilePhotoSource { camera, gallery }

/// Function signature for picking raw image bytes from camera or gallery.
typedef ProfilePhotoPicker = Future<Uint8List?> Function(
  ProfilePhotoSource source,
);

/// Maximum allowed base64 character length for a stored profile photo (~187 KB).
const int maxProfilePhotoBase64Length = 250000;

/// Maximum raw byte size before we downscale via [dart:ui].
const int _downscaleThresholdBytes = 120 * 1024;

/// Validates and downscales [rawBytes] if needed so it fits cleanly in Firestore.
Future<Uint8List> prepareProfilePhotoBytes(Uint8List rawBytes) async {
  if (rawBytes.isEmpty) {
    throw const FormatException('Selected photo is empty.');
  }

  Uint8List processed = rawBytes;
  if (processed.lengthInBytes > _downscaleThresholdBytes) {
    final codec = await ui.instantiateImageCodec(
      processed,
      targetWidth: 140,
    );
    final frame = await codec.getNextFrame();
    final byteData = await frame.image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    frame.image.dispose();
    codec.dispose();
    if (byteData == null) {
      throw const FormatException('Could not process selected photo.');
    }
    processed = byteData.buffer.asUint8List();
  }

  final encodedLen = base64Encode(processed).length;
  if (encodedLen > maxProfilePhotoBase64Length) {
    throw const FormatException(
      'Selected photo is too large. Please choose a smaller image.',
    );
  }
  return processed;
}

/// Default picker backed by [ImagePicker] for Android, iOS, and Web.
Future<Uint8List?> defaultPickProfilePhoto(ProfilePhotoSource source) async {
  final picker = ImagePicker();
  final picked = await picker.pickImage(
    source: source == ProfilePhotoSource.camera
        ? ImageSource.camera
        : ImageSource.gallery,
    maxWidth: 256,
    maxHeight: 256,
    imageQuality: 70,
  );
  if (picked == null) return null;
  final raw = await picked.readAsBytes();
  return prepareProfilePhotoBytes(raw);
}

/// Loads, saves, and removes a user's profile picture.
abstract class ProfilePhotoRepository {
  Future<Uint8List?> loadPhoto(String uid);
  Future<void> savePhoto(String uid, Uint8List bytes);
  Future<void> deletePhoto(String uid);
}
