import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:eventpass/app.dart';
import 'package:eventpass/auth_service.dart';
import 'package:eventpass/check_in_service.dart';
import 'package:eventpass/firebase_auth_repository.dart';
import 'package:eventpass/firebase_options.dart';
import 'package:eventpass/firestore_admin_repository.dart';
import 'package:eventpass/firestore_attendance_repository.dart';
import 'package:eventpass/firestore_event_repository.dart';
import 'package:eventpass/firestore_qr_repository.dart';
import 'package:eventpass/geolocator_location_provider.dart';
import 'package:eventpass/qr_publisher.dart';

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
  runApp(EventPassApp(
    auth: AuthService(authRepository, session: authRepository),
    admins: FirestoreAdminRepository(db),
    events: events,
    attendance: attendance,
    checkIn: CheckInService(events: events, attendance: attendance),
    location: const GeolocatorLocationProvider(),
    qrPublisherFor: (eventId) =>
        QrPublisher(repository: qrTokens, eventId: eventId),
  ));
}