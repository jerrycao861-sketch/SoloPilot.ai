import 'dart:js_interop';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'bootstrap.dart';

/// 浏览器能直接用系统字体（web/flutter_bootstrap.js 判断）。
@JS('paSystemFont')
external bool? get _systemFont;

SemanticsHandle? _browserSemantics;
Future<String>? _browserFont;

Future<String> _prepareBrowser() async {
  _browserSemantics ??= SemanticsBinding.instance.ensureSemantics();
  if (_systemFont ?? false) return 'system-ui';
  const family = 'PA Noto Sans CJK';
  final bytes = await http.readBytes(
    Uri.base.resolve('fonts/NotoSansCJKsc-Regular.subset.otf'),
  );
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  return family;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final font = await (_browserFont ??= _prepareBrowser());
  runApp(createApp(fontFamily: font));
}
