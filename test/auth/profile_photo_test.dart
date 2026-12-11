import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/profile_photo.dart';
import 'package:eventpass/auth/screens/profile_screen.dart';

/// A valid 1x1 transparent PNG in base64 so Flutter's image decoder succeeds.
final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _FakeProfilePhotoRepository implements ProfilePhotoRepository {
  final Map<String, Uint8List> photos = {};

  @override
  Future<Uint8List?> loadPhoto(String uid) async => photos[uid];

  @override
  Future<void> savePhoto(String uid, Uint8List bytes) async {
    photos[uid] = bytes;
  }

  @override
  Future<void> deletePhoto(String uid) async {
    photos.remove(uid);
  }
}

void main() {
  group('prepareProfilePhotoBytes', () {
    test('rejects empty bytes', () async {
      await expectLater(
        () => prepareProfilePhotoBytes(Uint8List(0)),
        throwsFormatException,
      );
    });

    test('keeps small valid image bytes intact', () async {
      final out = await prepareProfilePhotoBytes(_tinyPng);
      expect(out, isNotEmpty);
    });
  });

  group('ProfileScreen photo picker', () {
    testWidgets('takes a photo with camera, saves it, and can remove it',
        (tester) async {
      final repo = _FakeProfilePhotoRepository();
      ProfilePhotoSource? lastSource;

      await tester.pumpWidget(MaterialApp(
        home: ProfileScreen(
          user: const AppUser(uid: 'u1', email: 'student@school.edu'),
          roleLabel: 'Student',
          onSignOut: () async {},
          profilePhotos: repo,
          pickPhoto: (source) async {
            lastSource = source;
            return _tinyPng;
          },
        ),
      ));
      await tester.pumpAndSettle();

      // Initially shows initial 'S' and no background image.
      CircleAvatar avatar =
          tester.widget<CircleAvatar>(find.byKey(const Key('profileAvatar')));
      expect(avatar.backgroundImage, isNull);

      // Tap camera button and pick "Take a photo".
      await tester.tap(find.byKey(const Key('changeProfilePhotoButton')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('takeProfilePhotoOption')), findsOneWidget);
      expect(find.byKey(const Key('chooseGalleryPhotoOption')), findsOneWidget);
      expect(find.byKey(const Key('removeProfilePhotoOption')), findsNothing);

      await tester.tap(find.byKey(const Key('takeProfilePhotoOption')));
      await tester.pumpAndSettle();

      expect(lastSource, ProfilePhotoSource.camera);
      expect(repo.photos['u1'], isNotNull);
      avatar =
          tester.widget<CircleAvatar>(find.byKey(const Key('profileAvatar')));
      expect(avatar.backgroundImage, isA<MemoryImage>());

      // Open options again and choose from gallery.
      await tester.tap(find.byKey(const Key('changeProfilePhotoButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('removeProfilePhotoOption')), findsOneWidget);

      await tester.tap(find.byKey(const Key('chooseGalleryPhotoOption')));
      await tester.pumpAndSettle();
      expect(lastSource, ProfilePhotoSource.gallery);

      // Open options again and remove photo.
      await tester.tap(find.byKey(const Key('changeProfilePhotoButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('removeProfilePhotoOption')));
      await tester.pumpAndSettle();

      expect(repo.photos.containsKey('u1'), isFalse);
      avatar =
          tester.widget<CircleAvatar>(find.byKey(const Key('profileAvatar')));
      expect(avatar.backgroundImage, isNull);
    });

    testWidgets('cancelling photo picker leaves avatar unchanged',
        (tester) async {
      final repo = _FakeProfilePhotoRepository();

      await tester.pumpWidget(MaterialApp(
        home: ProfileScreen(
          user: const AppUser(uid: 'u1', email: 'student@school.edu'),
          roleLabel: 'Student',
          onSignOut: () async {},
          profilePhotos: repo,
          pickPhoto: (_) async => null,
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('changeProfilePhotoButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chooseGalleryPhotoOption')));
      await tester.pumpAndSettle();

      expect(repo.photos, isEmpty);
    });
  });
}
