/// 会话里新任务/新接单的通知位：任务 tab 的红点只由这里驱动。
///
/// Agent 服务 出 FirstTaskBundle（找到一批活）或 DepartCard（第一单已接下）时，
/// 会话把这些事实写进本 store；用户打开「任务」后清掉红点。
library;

import 'package:flutter/foundation.dart';

class TaskFeed extends ChangeNotifier {
  bool _hasNew = false;

  /// 有没有还没看过的任务（决定任务 tab 的红点）。
  bool get hasNew => _hasNew;

  /// 服务端给了新任务：点亮红点。
  void markNew() {
    if (_hasNew) return;
    _hasNew = true;
    notifyListeners();
  }

  /// 用户打开任务列表：清红点。
  void clear() {
    if (!_hasNew) return;
    _hasNew = false;
    notifyListeners();
  }
}
