import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

class LiveCamera {
  final _preview = ValueNotifier<CameraController?>(null);
  AppLifecycleListener? _lifecycle;
  Future<void>? _closing;
  var _opening = false;
  var _disposed = false;

  /// 打开后置摄像头；没有摄像头或没给权限时返回 false。
  Future<bool> start() async {
    if (!await _open()) return false;
    // 切到后台要让出相机，回来再打开。
    _lifecycle = AppLifecycleListener(onInactive: _close, onResume: _open);
    return true;
  }

  Future<bool> _open() async {
    if (_disposed || _opening || _preview.value != null) return false;
    _opening = true;
    CameraController? camera;
    try {
      await _closing;
      final all = await availableCameras();
      camera = CameraController(
        all.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => all.first,
        ),
        // 720p：看得清门店招牌，照片也不会太大。
        ResolutionPreset.high,
        enableAudio: false,
      );
      await camera.initialize();
      // 等授权时已经离开页面：马上关掉。
      if (_disposed) {
        await camera.dispose();
        return false;
      }
      _preview.value = camera;
      return true;
    } on Object {
      await camera?.dispose().catchError((Object _) {});
      return false;
    } finally {
      _opening = false;
    }
  }

  void _close() {
    final camera = _preview.value;
    if (camera == null) return;
    _preview.value = null;
    _closing = camera.dispose().catchError((Object _) {});
  }

  Widget view() => ValueListenableBuilder(
    valueListenable: _preview,
    builder: (context, camera, _) => camera == null
        ? const SizedBox.expand()
        : ClipRect(
            child: FittedBox(
              fit: BoxFit.cover,
              // 只定宽，高度由预览按自己的比例算，横竖屏都不变形。
              child: SizedBox(
                width: MediaQuery.sizeOf(context).width,
                child: CameraPreview(camera),
              ),
            ),
          ),
  );

  /// 拍下当前画面（JPEG 的 data URL）；画面还没出来或拍照失败时返回 null。
  Future<String?> capture() async {
    final camera = _preview.value;
    if (camera == null) return null;
    try {
      final photo = await camera.takePicture();
      final bytes = await photo.readAsBytes();
      // 插件把照片存在临时目录，读完就删。
      await File(photo.path).delete();
      return 'data:image/jpeg;base64,${base64Encode(bytes)}';
    } on Object {
      return null;
    }
  }

  void dispose() {
    _disposed = true;
    _lifecycle?.dispose();
    _close();
  }
}
