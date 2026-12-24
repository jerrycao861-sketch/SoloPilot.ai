import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'storage.dart';

SessionStorage platformStorage() => _SecureStorage();

class _SecureStorage implements SessionStorage {
  final _secure = const FlutterSecureStorage();
  @override
  Future<String?> read(String key) => _secure.read(key: key);
  @override
  Future<void> write(String key, String? value) => value == null
      ? _secure.delete(key: key)
      : _secure.write(key: key, value: value);
}
