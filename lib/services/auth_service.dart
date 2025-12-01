import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  AuthService._();

  static const _tokenKey = 'auth_token';

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  static Future<void> setToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  /// Fake refresh that just sets a static token.
  static Future<String> refreshToken() async {
    // In real app, call backend refresh endpoint here.
    const newToken = 'demo-token';
    await setToken(newToken);
    return newToken;
  }
}
