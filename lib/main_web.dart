import 'dart:js_interop';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import 'bootstrap.dart';
import 'data/services/prompt_inbox.dart';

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
    Uri.base.resolve('fonts/NotoSansCJKsc-Regular.otf'),
  );
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  return family;
}

/// Receives the landing page's recommended prompts while running in its iframe.
void _installPromptBridge() {
  web.window.addEventListener(
    'message',
    ((web.Event event) {
      final message = event as web.MessageEvent;
      if (message.origin != web.window.location.origin) return;
      final data = message.data;
      if (data == null) return;
      final raw = data.dartify();
      if (raw is! Map || raw['type'] != 'solopilot:prompt') return;
      final text = raw['text'];
      if (text is String) enqueuePrompt(text);
    }).toJS,
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _installPromptBridge();
  final font = await (_browserFont ??= _prepareBrowser());
  runApp(createApp(fontFamily: font));
}
