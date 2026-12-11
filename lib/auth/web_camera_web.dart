import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
import 'package:eventpass/auth/profile_photo.dart';

int _nextCameraViewId = 0;

/// Opens a live camera preview dialog in the browser using `getUserMedia` and
/// returns the captured JPEG bytes, or `null` if cancelled.
Future<Uint8List?> capturePhotoWithWebCamera(BuildContext context) {
  return showDialog<Uint8List>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _WebCameraCaptureDialog(),
  );
}

class _WebCameraCaptureDialog extends StatefulWidget {
  const _WebCameraCaptureDialog();

  @override
  State<_WebCameraCaptureDialog> createState() =>
      _WebCameraCaptureDialogState();
}

class _WebCameraCaptureDialogState extends State<_WebCameraCaptureDialog> {
  late final String _viewType;
  late final web.HTMLVideoElement _video;
  web.MediaStream? _stream;
  String _facingMode = 'user';
  bool _starting = true;
  bool _capturing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _viewType = 'eventpass-webcam-${_nextCameraViewId++}';
    _video = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..playsInline = true;
    _video.setAttribute('playsinline', 'true');
    _video.style
      ..width = '100%'
      ..height = '100%'
      ..objectFit = 'cover'
      ..transform = 'scaleX(-1)';

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _video,
    );
    _startCamera();
  }

  void _stopStream() {
    final stream = _stream;
    _stream = null;
    if (stream != null) {
      final tracks = stream.getTracks().toDart;
      for (final track in tracks) {
        track.stop();
      }
    }
    _video.srcObject = null;
  }

  Future<void> _startCamera() async {
    _stopStream();
    setState(() {
      _starting = true;
      _error = null;
    });

    try {
      final mediaDevices = web.window.navigator.mediaDevices;
      web.MediaStream stream;
      try {
        final preferred = web.MediaStreamConstraints(
          video: {
            'facingMode': _facingMode,
            'width': {'ideal': 512},
            'height': {'ideal': 512},
          }.jsify()!,
          audio: false.toJS,
        );
        stream = await mediaDevices.getUserMedia(preferred).toDart;
      } catch (_) {
        // Fallback for desktop USB webcams that reject facingMode constraints.
        final fallback = web.MediaStreamConstraints(
          video: true.toJS,
          audio: false.toJS,
        );
        stream = await mediaDevices.getUserMedia(fallback).toDart;
      }

      if (!mounted) {
        final tracks = stream.getTracks().toDart;
        for (final track in tracks) {
          track.stop();
        }
        return;
      }

      _stream = stream;
      _video.style.transform = _facingMode == 'user' ? 'scaleX(-1)' : 'none';
      _video.srcObject = stream;
      await _video.play().toDart;

      if (!mounted) return;
      setState(() => _starting = false);
    } catch (e) {
      debugPrint('Web camera access failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error =
            'Could not access your camera. Allow camera permission in your browser and try again.';
      });
    }
  }

  Future<void> _switchCamera() async {
    if (_starting || _capturing) return;
    _facingMode = _facingMode == 'user' ? 'environment' : 'user';
    await _startCamera();
  }

  Future<void> _capture() async {
    if (_starting || _capturing || _stream == null) return;
    final vw = _video.videoWidth;
    final vh = _video.videoHeight;
    if (vw <= 0 || vh <= 0) {
      setState(() => _error = 'Camera feed is still loading. Try again.');
      return;
    }

    setState(() => _capturing = true);
    try {
      const outSize = 256;
      final side = vw < vh ? vw : vh;
      final sx = ((vw - side) / 2).round();
      final sy = ((vh - side) / 2).round();

      final canvas = web.HTMLCanvasElement()
        ..width = outSize
        ..height = outSize;
      final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
      if (ctx == null) {
        throw const FormatException('Could not capture photo from camera.');
      }
      if (_facingMode == 'user') {
        ctx.translate(outSize.toDouble(), 0);
        ctx.scale(-1, 1);
      }
      ctx.drawImage(
        _video,
        sx,
        sy,
        side,
        side,
        0,
        0,
        outSize,
        outSize,
      );

      final dataUrl = canvas.toDataURL('image/jpeg', 0.82.toJS);
      final comma = dataUrl.indexOf(',');
      if (comma < 0) {
        throw const FormatException('Could not encode captured photo.');
      }
      final rawBytes = base64Decode(dataUrl.substring(comma + 1));
      final prepared = await prepareProfilePhotoBytes(rawBytes);
      _stopStream();
      if (!mounted) return;
      Navigator.of(context).pop(prepared);
    } catch (e) {
      debugPrint('Web camera capture failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = 'Could not capture photo. Please try again.';
      });
    }
  }

  @override
  void dispose() {
    _stopStream();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Take a photo')),
          IconButton(
            tooltip: 'Switch camera',
            onPressed: (_starting || _capturing) ? null : _switchCamera,
            icon: const Icon(Icons.cameraswitch_outlined),
          ),
        ],
      ),
      content: SizedBox(
        width: 300,
        height: 300,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: ColoredBox(
            color: Colors.black,
            child: Stack(
              fit: StackFit.expand,
              children: [
                HtmlElementView(viewType: _viewType),
                if (_starting)
                  const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                if (_error != null)
                   ColoredBox(
                    color: Colors.black87,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.videocam_off_outlined,
                            color: Colors.white70,
                            size: 40,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: _startCamera,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _capturing
              ? null
              : () {
                  _stopStream();
                  Navigator.of(context).pop();
                },
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: (_starting || _capturing || _error != null)
              ? null
              : _capture,
          icon: const Icon(Icons.camera_alt_rounded, size: 18),
          label: Text(_capturing ? 'Capturing...' : 'Capture'),
        ),
      ],
    );
  }
}
