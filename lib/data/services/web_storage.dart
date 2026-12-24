import 'package:web/web.dart' as web;

import 'storage.dart';

SessionStorage platformStorage() => _WebStorage();

class _WebStorage implements SessionStorage {
  web.Storage _area(String key) => key.endsWith('/login')
      ? web.window.sessionStorage
      : web.window.localStorage;
  @override
  Future<String?> read(String key) async => _area(key).getItem(key);
  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      _area(key).removeItem(key);
    } else {
      _area(key).setItem(key, value);
    }
  }
}
