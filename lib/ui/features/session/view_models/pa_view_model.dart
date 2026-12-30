import 'package:flutter/foundation.dart';

import '../../../../data/repositories/pa_repository.dart';
import '../../../../data/services/gateway.dart';
import '../../../../domain/models/session.dart';

class PaViewModel extends ChangeNotifier {
  PaViewModel(this.repository) {
    repository.gateway.onUnauthorized = _expire;
  }
  final PaRepository repository;
  LoginSession? session;
  String? error;
  bool busy = false, _disposed = false;

  /// 登录凭据在用的时候失效了（比如同一账号在别处登录）：登录页一进来就拉起登录窗口。
  bool sessionExpired = false;

  String? get username => session?.userId;
  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _execute(Future<void> Function() operation) async {
    if (busy || _disposed) return;
    busy = true;
    error = null;
    sessionExpired = false;
    _changed();
    try {
      await operation();
    } on GatewayFailure catch (failure) {
      if (failure.status == 401 && session != null) await _clear();
      error = failure.message;
    } catch (_) {
      error = '暂时无法连接服务，请稍后重试。';
    } finally {
      busy = false;
      _changed();
    }
  }

  Future<void> _expire(String token) async {
    if (_disposed || session?.token != token) return;
    await _clear();
    error = '登录已过期，请重新登录。';
    sessionExpired = true;
    _changed();
  }

  /// 用户关掉了因失效拉起的登录窗口：提示也一起收掉。
  void dismissExpiry() {
    if (!sessionExpired) return;
    sessionExpired = false;
    error = null;
    _changed();
  }

  Future<void> _clear() async {
    session = null;
    await repository.forgetSession();
  }

  /// PC 演示入口（?flow=login）每次进入都以登录页为起点：只清掉本地保存的
  /// 登录态，不动当前页面里已经加载的对话 / 经营数据；具体重置仍由
  /// 「重置演示」的 reset 参数负责。
  Future<void> clearStoredSession() async {
    await _clear();
    error = null;
    sessionExpired = false;
    _changed();
  }

  Future<void> initialize() => _execute(() async {
    session = await repository.session();
  });

  Future<void> sendSms(String phone, String platform) =>
      _execute(() => repository.sendSms(phone, platform));
  Future<void> loginByPhone(
    String phone,
    String code,
    String platform, {
    required bool agreed,
  }) => _execute(() async {
    session = await repository.phoneLogin(
      phone,
      code,
      platform,
      agreed: agreed,
    );
  });
  Future<void> loginByMockDevice({required bool agreed}) => _execute(() async {
    session = await repository.mockOneClickLogin(agreed: agreed);
  });

  Future<void> logout() => _execute(() async {
    try {
      if (session case final current?) await repository.revokeSession(current);
    } finally {
      await _clear();
    }
  });
  @override
  void dispose() {
    _disposed = true;
    repository.close();
    super.dispose();
  }
}
