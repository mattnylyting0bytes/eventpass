import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

typedef ScannerBuilder = Widget Function(void Function(String raw) onScanned);

/// The real camera scanner. Tests pass their own builder instead.
Widget cameraScannerBuilder(void Function(String raw) onScanned) {
  return MobileScanner(
    onDetect: (capture) {
      for (final barcode in capture.barcodes) {
        final raw = barcode.rawValue;
        if (raw != null) {
          onScanned(raw);
          return;
        }
      }
    },
    errorBuilder: (context, error) => const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'The camera is not available. Allow camera access in settings, then reopen this screen.',
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );
}