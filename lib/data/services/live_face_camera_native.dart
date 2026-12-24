import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

/// 活体视频取景：前置摄像头预览 + 录像。
///
/// 与 [LiveCamera]（后置、拍照）分开，因为人脸核身需要前置镜头和连续录像，
/// 且两者的分辨率 / 生命周期策略不同。
class LiveFaceCamera {
  final _preview = ValueNotifier<CameraController?>(null);
  AppLifecycleListener? _lifecycle;
  Future<void>? _closing;
  var _opening = false;
  var _disposed = false;

  /// 打开前置摄像头；没有摄像头或没给权限时返回 false。
  Future<bool> start() async {
    if (!await _open()) return false;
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
          (c) => c.lensDirection == CameraLensDirection.front,
          orElse: () => all.first,
        ),
        // 480p：人脸近景够用，且压低视频体积（网关 nginx 上传上限 3MB）。
        ResolutionPreset.low,
        enableAudio: false,
      );
      await camera.initialize();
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
              child: SizedBox(
                width: MediaQuery.sizeOf(context).width,
                child: CameraPreview(camera),
              ),
            ),
          ),
  );

  /// 开始录像；摄像头未就绪时抛 [StateError]。
  Future<void> startRecording() async {
    final camera = _preview.value;
    if (camera == null) throw StateError('摄像头未就绪');
    await camera.startVideoRecording();
  }

  /// 结束录像并返回视频文件；失败返回 null。
  Future<XFile?> stopRecording() async {
    final camera = _preview.value;
    if (camera == null) return null;
    try {
      return await camera.stopVideoRecording();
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
