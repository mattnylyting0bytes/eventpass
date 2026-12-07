import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/qr/qr.dart';
import 'package:eventpass/qr/qr_publisher.dart';

Widget _defaultQr(String data) => QrImageView(
      data: data,
      size: 240,
      backgroundColor: Colors.white,
      eyeStyle: const QrEyeStyle(
        eyeShape: QrEyeShape.square,
        color: Colors.black,
      ),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: Colors.black,
      ),
    );

class QrDisplayScreen extends StatefulWidget {
  const QrDisplayScreen({
    super.key,
    required this.publisher,
    this.rotateEverySeconds = 10,
    this.qrBuilder = _defaultQr,
    required this.now,
  });

  final QrPublisher publisher;
  final int rotateEverySeconds;
  final Widget Function(String data) qrBuilder;
  final DateTime Function() now;

  @override
  State<QrDisplayScreen> createState() => _QrDisplayScreenState();
}

class _QrDisplayScreenState extends State<QrDisplayScreen> {
  Timer? _ticker;
  String? _payload;
  bool _failed = false;
  bool _busy = false;
  late int _secondsLeft = widget.rotateEverySeconds;

  @override
  void initState() {
    super.initState();
    _rotate();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _tick() {
    if (_secondsLeft > 1) {
      setState(() => _secondsLeft--);
    } else {
      _rotate();
    }
  }

  Future<void> _rotate() async {
    if (_busy) return;
    _busy = true;
    String? payload;
    var failed = false;
    try {
      final window = await widget.publisher.rotateAndPublish(widget.now());
      payload = buildQrPayload(
        eventId: widget.publisher.eventId,
        token: window.current.value,
      );
    } catch (e) {
      debugPrint('QR publish failed: ${e.runtimeType}');
      failed = true;
    } finally {
      _busy = false;
    }
    if (!mounted) return;
    setState(() {
      _payload = payload;
      _failed = failed;
      _secondsLeft = widget.rotateEverySeconds;
    });
  }

  @override
  Widget build(BuildContext context) {
    final payload = _payload;
    return Scaffold(
      appBar: AppBar(title: const Text('Event QR code')),
      extendBodyBehindAppBar: true,
      body: AmbientBackground(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: GlassCard(
                highlighted: true,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (payload != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          color: Colors.white,
                          padding: const EdgeInsets.all(12),
                          child: widget.qrBuilder(payload),
                        ),
                      )
                    else if (!_failed)
                      const SizedBox(
                        width: 240,
                        height: 240,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    const SizedBox(height: 18),
                    if (_failed)
                      Text(
                        'Could not update the code. Retrying...',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text('New code in $_secondsLeft s'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
