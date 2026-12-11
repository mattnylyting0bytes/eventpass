import 'package:flutter/material.dart';

/// Opens the EventPass Terms & Conditions dialog.
Future<void> showTermsAndConditionsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('termsDialog'),
      title: const Text('Terms & Conditions'),
      content: const SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '1. Authorized Use',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 4),
            Text(
              'EventPass is for university event attendance only. Use your own account and do not share credentials, QR codes, or single-use check-in codes.',
            ),
            SizedBox(height: 12),
            Text(
              '2. Location & Anti-Cheat',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 4),
            Text(
              'Your device location is checked only during event check-in or venue setup to verify attendance within the event geofence. Fake or mocked GPS locations are prohibited and may be logged.',
            ),
            SizedBox(height: 12),
            Text(
              '3. Privacy & Audit Logging',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 4),
            Text(
              'Your email, check-in timestamps, and security-relevant actions are stored in Firebase to maintain accurate attendance records and protect account security.',
            ),
            SizedBox(height: 12),
            Text(
              '4. Account Access',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 4),
            Text(
              'Administrators may review security reports, adjust roles, or suspend access if unauthorized or suspicious activity is detected.',
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const Key('closeTermsButton'),
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
