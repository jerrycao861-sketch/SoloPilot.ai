import 'dart:async';

import 'package:url_launcher/url_launcher.dart';

/// 交给系统打开：浏览器、地图或拨号。
void openExternal(String url) => unawaited(_launch(Uri.parse(url)));

Future<void> _launch(Uri uri) async {
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object {
    // 设备上没有能打开它的应用（如平板没有拨号）。
  }
}

bool get inWeChat => false;
