// 活体视频取景（faceAuthentication 的 Flutter 原生版）：前置摄像头 + 录像。
export 'live_face_camera_native.dart'
    if (dart.library.js_interop) 'live_face_camera_web.dart';
