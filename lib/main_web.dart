import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import 'bootstrap.dart';
import 'data/services/prompt_inbox.dart';
import 'data/solo_store.dart';

/// 浏览器能直接用系统字体（web/flutter_bootstrap.js 判断）。
@JS('paSystemFont')
external bool? get _systemFont;

/// 手机（或窄屏）首帧走轻字库，完整 GB2312 字库在首帧后后台补齐。
@JS('paMobile')
external bool? get _mobile;

const _fullFamily = 'PA Noto Sans CJK';
const _mobileFamily = 'PA Noto Sans CJK Mobile';

/// 全量字库在移动端作为 fontFamilyFallback 注册。不能用同一个 family 再
/// 加载一次：同 family 同字重的多个字体不会合并成“字库并集”，实测会把首帧
/// 轻字库里的缺字继续渲染成豆腐块。
const _fullFallbackFamily = 'PA Noto Sans CJK Full';
const _mobileFont = 'fonts/NotoSansCJKsc-Mobile.otf';
const _fullFont = 'fonts/NotoSansCJKsc-Regular.otf';

SemanticsHandle? _browserSemantics;
Future<({String family, List<String>? fallback})>? _browserFont;

Future<void> _loadNotoFont(String family, String path) async {
  final bytes = await http.readBytes(Uri.base.resolve(path));
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}

/// 首帧真正上屏（boot 遮罩开始隐藏）后，再把 GB2312 全量字库补成 fallback
/// family，供自由输入 / 长回复里的非常用字使用。用引擎的
/// `flutter-first-frame` 事件而不是 postFrame：后者发生在引擎发事件之前，
/// 若此时开始下载 800 KB 字库，会把首帧事件 / 遮罩隐藏一起拖慢。
void _warmFullFontAfterFirstFrame() {
  var started = false;
  web.window.addEventListener(
    'flutter-first-frame',
    ((web.Event _) {
      if (started) return;
      started = true;
      unawaited(() async {
        try {
          await _loadNotoFont(_fullFallbackFamily, _fullFont);
        } catch (error) {
          // 后台补字库失败不应影响已渲染的页面与核心交互。
          debugPrint('[pa] background full-font warmup failed: $error');
        }
      }());
    }).toJS,
  );
}

Future<({String family, List<String>? fallback})> _prepareBrowser() async {
  _browserSemantics ??= SemanticsBinding.instance.ensureSemantics();
  if (_systemFont ?? false) return (family: 'system-ui', fallback: null);
  final mobile = _mobile ?? false;
  if (!mobile) {
    await _loadNotoFont(_fullFamily, _fullFont);
    return (family: _fullFamily, fallback: null);
  }
  // 首屏只等 Mobile 子集（约 180 KB），显著小于 800 KB+ 的完整字库。
  await _loadNotoFont(_mobileFamily, _mobileFont);
  _warmFullFontAfterFirstFrame();
  return (family: _mobileFamily, fallback: [_fullFallbackFamily]);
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
  // PC 官网「重置演示」与 ?reset=1 都会一键恢复 P0 初始预置态，并清掉 URL 中
  // 的 reset 参数，避免之后普通刷新又把已经做过的操作重置。
  if (Uri.base.queryParameters.containsKey('reset')) {
    soloStore.reset();
    final query = Map<String, String>.from(Uri.base.queryParameters)
      ..remove('reset');
    final cleaned = Uri.base.replace(queryParameters: query).toString();
    web.window.history.replaceState(null, '', cleaned);
  }
  _installPromptBridge();
  final font = await (_browserFont ??= _prepareBrowser());
  runApp(createApp(fontFamily: font.family, fontFamilyFallback: font.fallback));
}
