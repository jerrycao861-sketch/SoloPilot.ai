import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 旧版 App 的 rpx：屏宽 750 等分，宽过 402 的屏按 402 算（原设计稿 `pages.json` 的 maxWidth）。
///
/// 缩放统一走 flutter_screenutil：应用运行时读 [ScreenUtil] 的逻辑屏宽（与 `.w` / `.sp` 同源）；
/// 组件测试直接 pump widget、没有 ScreenUtilInit 时，回退到 platformDispatcher 的逻辑屏宽，
/// 两者在 750 基准下等价，保证测试与旧实现行为一致。
double rpx(num value) {
  final width = _screenWidth();
  return value * (width <= 0 ? 402 : min(width, 402)) / 750;
}

double _screenWidth() {
  try {
    final sw = ScreenUtil().screenWidth;
    if (sw > 0) return sw;
  } catch (_) {
    // ScreenUtil 尚未 init（测试直接 pump widget），走 platformDispatcher 回退。
  }
  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isEmpty) return 0;
  return views.first.physicalSize.width / views.first.devicePixelRatio;
}

/// 金额和统计数字的字体（旧版 App 的 font-app-number）：只有数字和金额符号，其余字用系统字体。
/// 字形由 tool/number_font.py 生成。
const paNumberFont = 'PaNumber';
const paNumberFallback = ['PA Noto Sans CJK', 'system-ui'];
