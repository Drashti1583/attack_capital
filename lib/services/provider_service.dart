import 'package:shared_preferences/shared_preferences.dart';

class ProviderService {
  ProviderService._();

  static const _keyName = 'provider_name';

  static Future<String?> getName() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_keyName);
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return value;
  }

  static Future<void> setName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyName, name.trim());
  }
}
