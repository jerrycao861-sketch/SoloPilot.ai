import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'page_kit.dart';
import 'rpx.dart';

/// 三个红点：「任务」入口、任务页的「待开始」、「钱包」入口。
enum RedDot { orders, pending, wallet }

/// 红点亮不亮（原设计稿 的 firstBundle.ts taskNotice、walletNotice.ts）：会话里出了新的挑活结果、到账卡就亮，
/// 看过就灭。记的是「哪张卡亮的、看过哪张」，存在本机，刷新后不变。
class RedDots extends ChangeNotifier {
  RedDots({required Future<String?> Function() read, required this._write}) {
    _ready = _load(read);
  }

  final Future<void> Function(String) _write;
  late final Future<void> _ready;
  final _latest = <String, String>{}, _seen = <String, String>{};
  var _disposed = false;

  Future<void> _load(Future<String?> Function() read) async {
    try {
      final raw = await read();
      if (raw == null) return;
      final saved = jsonDecode(raw) as Map<String, dynamic>;
      _latest.addAll((saved['latest'] as Map).cast());
      _seen.addAll((saved['seen'] as Map).cast());
    } catch (_) {
      // 读不到就当没有红点。
    }
    if (!_disposed) notifyListeners();
  }

  bool lit(RedDot dot) =>
      _latest[dot.name] != null && _latest[dot.name] != _seen[dot.name];

  /// 当前会话里每个红点对应的最新一张卡；没有的就不亮（比如换了场景）。
  Future<void> show(Map<RedDot, String> cards) => _change(() {
    final next = {for (final e in cards.entries) e.key.name: e.value};
    if (RedDot.values.every((d) => next[d.name] == _latest[d.name])) {
      return false;
    }
    _latest
      ..clear()
      ..addAll(next);
    return true;
  });

  /// 看过了。
  Future<void> clear(RedDot dot) => _change(() {
    if (!lit(dot)) return false;
    _seen[dot.name] = _latest[dot.name]!;
    return true;
  });

  Future<void> _change(bool Function() change) async {
    await _ready;
    if (_disposed || !change()) return;
    notifyListeners();
    try {
      await _write(jsonEncode({'latest': _latest, 'seen': _seen}));
    } catch (_) {
      // 存不了就只在这次打开期间生效。
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// 红点本身（12rpx）。
class RedDotMark extends StatelessWidget {
  const RedDotMark({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: rpx(12),
    height: rpx(12),
    decoration: const BoxDecoration(color: paDanger, shape: BoxShape.circle),
  );
}

/// 打开页面就算看过 [dot]。
class SeenOnOpen extends StatefulWidget {
  const SeenOnOpen({
    super.key,
    required this.dots,
    required this.dot,
    required this.child,
  });
  final RedDots? dots;
  final RedDot dot;
  final Widget child;

  @override
  State<SeenOnOpen> createState() => _SeenOnOpenState();
}

class _SeenOnOpenState extends State<SeenOnOpen> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.dots?.clear(widget.dot));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
