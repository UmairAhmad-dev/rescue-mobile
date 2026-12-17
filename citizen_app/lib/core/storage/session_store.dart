
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionStore {
  SessionStore._();

  static const FlutterSecureStorage _storage =
  FlutterSecureStorage();

  static const String _tokenKey = 'rescue_auth_token';
  static const String _rememberKey = 'rescue_remember_user';

  static String? _memoryToken;

  static Future<void> saveToken(
      String token, {
        required bool rememberMe,
      }) async {
    _memoryToken = token;

    await _storage.write(
      key: _rememberKey,
      value: rememberMe.toString(),
    );

    await _storage.write(
      key: _tokenKey,
      value: token,
    );
  }

  static Future<String?> getToken() async {
    if (_memoryToken != null && _memoryToken!.isNotEmpty) {
      return _memoryToken;
    }

    final remember = await _storage.read(key: _rememberKey);

    if (remember != 'true') {
      return null;
    }

    _memoryToken = await _storage.read(key: _tokenKey);

    return _memoryToken;
  }

  static Future<void> clear() async {
    _memoryToken = null;

    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _rememberKey);
  }
}
