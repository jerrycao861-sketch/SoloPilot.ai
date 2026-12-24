import 'dart:js_interop';

import 'package:camera/camera.dart' show XFile;
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// Web 版活体取景：前置摄像头预览；录像暂不支持（原生 App 走 camera 插件）。
class LiveFaceCamera {
  web.MediaStream? _stream;
  web.HTMLVideoElement? _video;
  var _disposed = false;

  Future<bool> start() async {
    try {
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(
            web.MediaStreamConstraints(
              video: web.MediaTrackConstraints(
                facingMode: {'ideal': 'user'}.jsify()!,
              ),
              audio: false.toJS,
            ),
          )
          .toDart;
      _stream = stream;
      if (_disposed) _stop();
      return !_disposed;
    } on Object {
      return false;
    }
  }

  Widget view() => HtmlElementView.fromTagName(
    tagName: 'video',
    onElementCreated: (element) {
      _video = (element as web.HTMLVideoElement)
        ..autoplay = true
        ..muted = true
        ..playsInline = true
        ..srcObject = _stream;
      _video!.style
        ..width = '100%'
        ..height = '100%'
        ..objectFit = 'cover'
        ..pointerEvents = 'none';
    },
  );

  Future<void> startRecording() async {
    throw UnimplementedError('Web 暂不支持活体录像，请在 App 内完成人脸核身');
  }

  Future<XFile?> stopRecording() async => null;

  void _stop() {
    for (final track in _stream?.getTracks().toDart ?? const []) {
      track.stop();
    }
    _stream = null;
  }

  void dispose() {
    _disposed = true;
    _stop();
  }
}
