import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:eventpass/app.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/codes/firestore_single_use_code_repository.dart';
import 'package:eventpass/attendance/firestore_attendance_repository.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/firebase_auth_repository.dart';
import 'package:eventpass/auth/firestore_admin_repository.dart';
import 'package:eventpass/core/geolocator_location_provider.dart';
import 'package:eventpass/events/firestore_event_repository.dart';
import 'package:eventpass/firebase_options.dart';
import 'package:eventpass/qr/firestore_qr_repository.dart';
import 'package:eventpass/qr/qr_publisher.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    runApp(MaterialApp(
      home: Scaffold(body: Center(child: Text('Startup failed: $e'))),
    ));
    return;
  }
  final db = FirebaseFirestore.instance;
  final authRepository = FirebaseAuthRepository(FirebaseAuth.instance);
  final events = FirestoreEventRepository(db);
  final attendance = FirestoreAttendanceRepository(db);
  final qrTokens = FirestoreQrTokenRepository(db);
  final codes = FirestoreSingleUseCodeRepository(db);
  runApp(EventPassApp(
    auth: AuthService(authRepository, session: authRepository),
    admins: FirestoreAdminRepository(db),
    events: events,
    eventCanceller: events,
    attendance: attendance,
    codes: codes,
    checkIn: CheckInService(
      events: events,
      attendance: attendance,
      codes: codes,
    ),
    location: const GeolocatorLocationProvider(),
    qrPublisherFor: (eventId) =>
        QrPublisher(repository: qrTokens, eventId: eventId),
  ));
}