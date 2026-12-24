import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

class LiveCamera {
  web.MediaStream? _stream;
  web.HTMLVideoElement? _video;
  var _disposed = false;

  /// 打开后置摄像头；没有摄像头或没给权限时返回 false。
  Future<bool> start() async {
    try {
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(
            web.MediaStreamConstraints(
              video: web.MediaTrackConstraints(
                facingMode: {'ideal': 'environment'}.jsify()!,
              ),
              audio: false.toJS,
            ),
          )
          .toDart;
      _stream = stream;
      // 等授权时已经离开页面：马上关掉。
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

  /// 抓当前一帧，长边 1024 的 JPEG（同 photo_pick_web.dart）；画面还没出来时返回 null。
  Future<String?> capture() async {
    final video = _video;
    if (video == null || video.videoWidth == 0) return null;
    final w = video.videoWidth, h = video.videoHeight;
    final scale = 1024 / (w > h ? w : h);
    final s = scale < 1 ? scale : 1.0;
    final canvas = web.HTMLCanvasElement()
      ..width = (w * s).round()
      ..height = (h * s).round();
    (canvas.getContext('2d')! as web.CanvasRenderingContext2D).drawImage(
      video,
      0,
      0,
      canvas.width,
      canvas.height,
    );
    return canvas.toDataURL('image/jpeg', 0.72.toJS);
  }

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
