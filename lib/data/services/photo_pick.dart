// 选照片（拍照 / 相册）：H5 用浏览器的文件选择，压缩成 data URL（同 FulfillmentEvidenceSheet.vue）。
// 原生用系统相机和相册（image_picker），压缩口径一致。
import 'package:flutter/widgets.dart';

export 'photo_pick_native.dart'
    if (dart.library.js_interop) 'photo_pick_web.dart';

/// 原生要先问「拍照还是相册」，选择框开在这个导航上（见 app.dart）。
final photoNavigator = GlobalKey<NavigatorState>();

class PhotoPickFailure implements Exception {
  const PhotoPickFailure(this.message);
  final String message;
}
