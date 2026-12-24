import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'photo_pick.dart';

/// 先问拍照还是相册，再打开系统相机 / 相册。每张按长边 1024 压成 JPEG 的 data URL（同 H5）。
/// 取消选择返回空列表。
Future<List<String>> pickPhotos({required int max}) async {
  final context = photoNavigator.currentContext;
  if (max <= 0 || context == null) return const [];
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.white,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (label, icon, source) in const [
            ('拍照', Icons.photo_camera_outlined, ImageSource.camera),
            ('从相册选择', Icons.photo_outlined, ImageSource.gallery),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () => Navigator.of(context).pop(source),
            ),
        ],
      ),
    ),
  );
  if (source == null) return const [];
  const edge = 1024.0, quality = 72;
  final picker = ImagePicker();
  try {
    final files = source == ImageSource.gallery && max > 1
        ? await picker.pickMultiImage(
            maxWidth: edge,
            maxHeight: edge,
            imageQuality: quality,
            limit: max,
          )
        : [
            ?await picker.pickImage(
              source: source,
              maxWidth: edge,
              maxHeight: edge,
              imageQuality: quality,
            ),
          ];
    return [
      // 相册里的 PNG 压缩后仍是 PNG，按文件头写类型。
      for (final file in files.take(max)) _dataUrl(await file.readAsBytes()),
    ];
  } on PlatformException catch (error) {
    throw PhotoPickFailure(switch (error.code) {
      'camera_access_denied' => '请在系统设置中允许使用相机。',
      'photo_access_denied' => '请在系统设置中允许访问相册。',
      'no_available_camera' => '这台设备没有可用的相机，请从相册选择。',
      _ => '照片处理失败，请重新选择。',
    });
  } on Object {
    throw const PhotoPickFailure('照片处理失败，请重新选择。');
  }
}

String _dataUrl(Uint8List bytes) {
  final png = bytes.length > 1 && bytes[0] == 0x89 && bytes[1] == 0x50;
  return 'data:image/${png ? 'png' : 'jpeg'};base64,${base64Encode(bytes)}';
}
