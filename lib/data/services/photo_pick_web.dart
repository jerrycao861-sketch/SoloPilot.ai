import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'photo_pick.dart';

/// 打开浏览器的选图（手机上可选拍照或相册），每张按长边 1024 压成 JPEG 0.72 的 data URL
/// （FulfillmentEvidenceSheet.vue 的 compress）。取消选择返回空列表。
Future<List<String>> pickPhotos({required int max}) async {
  if (max <= 0) return const [];
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/*'
    ..multiple = max > 1
    ..hidden = true.toJS;
  web.document.body!.append(input);
  final picked = Completer<List<web.File>>();
  input.addEventListener(
    'change',
    ((web.Event _) {
      final files = input.files;
      picked.complete([
        for (var i = 0; files != null && i < files.length; i++) files.item(i)!,
      ]);
    }).toJS,
  );
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!picked.isCompleted) picked.complete(const []);
    }).toJS,
  );
  input.click();
  try {
    final files = await picked.future;
    final out = <String>[];
    for (final file in files.take(max)) {
      out.add(await _compress(file));
    }
    return out;
  } on Object {
    throw const PhotoPickFailure('照片处理失败，请重新选择。');
  } finally {
    input.remove();
  }
}

Future<String> _compress(web.File file) async {
  final url = web.URL.createObjectURL(file);
  try {
    final image = web.HTMLImageElement()..src = url;
    await image.decode().toDart;
    final w = image.naturalWidth, h = image.naturalHeight;
    final scale = 1024 / (w > h ? w : h);
    final s = scale < 1 ? scale : 1.0;
    final canvas = web.HTMLCanvasElement()
      ..width = (w * s).round().clamp(1, 1 << 20)
      ..height = (h * s).round().clamp(1, 1 << 20);
    final context = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
    context.drawImage(image, 0, 0, canvas.width, canvas.height);
    return canvas.toDataURL('image/jpeg', 0.72.toJS);
  } finally {
    web.URL.revokeObjectURL(url);
  }
}
