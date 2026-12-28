
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionService {
  static const FlutterSecureStorage _storage =
      FlutterSecureStorage();

  static const String _tokenKey = 'coffeelab_token';
  static const String _userKey = 'coffeelab_user';
  static const String _expiryKey = 'coffeelab_expiry';

  // Save login session
  static Future<void> saveSession({
    required String token,
    required Map<String, dynamic> user,
  }) async {
    final expiry = DateTime.now().toUtc().add(
      const Duration(hours: 24),
    );

    await _storage.write(
      key: _tokenKey,
      value: token,
    );

    await _storage.write(
      key: _userKey,
      value: jsonEncode(user),
    );

    await _storage.write(
      key: _expiryKey,
      value: expiry.toIso8601String(),
    );
  }

  // Retrieve session token
  static Future<String?> getToken() async {
    if (!await isLoggedIn()) {
      return null;
    }

    return _storage.read(key: _tokenKey);
  }

  // Retrieve logged-in user
  static Future<Map<String, dynamic>?> getUser() async {
    if (!await isLoggedIn()) {
      return null;
    }

    final data = await _storage.read(key: _userKey);

    if (data == null) return null;

    try {
      return jsonDecode(data) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  // Retrieve account role
  static Future<String?> getRole() async {
    final user = await getUser();
    return user?['role']?.toString();
  }

  // Check session expiration
  static Future<bool> isLoggedIn() async {
    final token = await _storage.read(key: _tokenKey);
    final expiry = await _storage.read(key: _expiryKey);

    if (token == null || token.isEmpty || expiry == null) {
      return false;
    }

    final expiryDate = DateTime.tryParse(expiry);

    if (expiryDate == null ||
        !DateTime.now().toUtc().isBefore(expiryDate)) {
      await clearSession();
      return false;
    }

    return true;
  }

  // Clear local session during logout
  static Future<void> clearSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
    await _storage.delete(key: _expiryKey);
  }
}
