import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocaleProvider extends ChangeNotifier {
  LocaleProvider([this._locale = const Locale('pt')]);

  // Not an account key, so signing out keeps it.
  static const _key = 'locale';

  Locale _locale;

  Locale get locale => _locale;

  /// Awaited before the app starts, so the first screen is already translated.
  static Future<LocaleProvider> load() async {
    final prefs = await SharedPreferences.getInstance();
    return LocaleProvider(Locale(prefs.getString(_key) == 'en' ? 'en' : 'pt'));
  }

  void toggleLocale() {
    setLocale(Locale(_locale.languageCode == 'pt' ? 'en' : 'pt'));
  }

  void setLocale(Locale locale) {
    _locale = locale;
    notifyListeners();
    unawaited(_save(locale));
  }

  Future<void> _save(Locale locale) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, locale.languageCode);
  }
}
