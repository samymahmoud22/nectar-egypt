import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLocaleCubit extends Cubit<Locale> {
  final SharedPreferences _prefs;
  static const String _localeKey = 'app_locale';

  AppLocaleCubit(this._prefs)
    : super(Locale(_prefs.getString(_localeKey) ?? 'en'));

  bool get isArabic => state.languageCode == 'ar';

  Future<void> setLocale(String languageCode) async {
    final code = languageCode == 'ar' ? 'ar' : 'en';
    await _prefs.setString(_localeKey, code);
    emit(Locale(code));
  }

  Future<void> toggleLocale() async {
    await setLocale(isArabic ? 'en' : 'ar');
  }
}
