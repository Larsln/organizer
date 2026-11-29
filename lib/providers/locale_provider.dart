import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the language chosen in the settings and remembers it across starts.
/// A null [locale] means "follow the system language".
class LocaleProvider extends ChangeNotifier {
  static const _prefsKey = 'app_locale';

  Locale? _locale;

  Locale? get locale => _locale;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_prefsKey);
      if (code != null && code.isNotEmpty) _locale = Locale(code);
    } catch (_) {
      // Preferences unavailable: fall back to the system language.
    }
  }

  void setLocale(Locale? locale) {
    _locale = locale;
    notifyListeners();
    _persist(locale);
  }

  Future<void> _persist(Locale? locale) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (locale == null) {
        await prefs.remove(_prefsKey);
      } else {
        await prefs.setString(_prefsKey, locale.languageCode);
      }
    } catch (_) {
      // Not persisting the language is not worth interrupting the user for.
    }
  }
}
