import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Non-sensitive persisted preferences + drafts.
class LocalStore {
  LocalStore(this._prefs);
  final SharedPreferences _prefs;

  static Future<LocalStore> create() async =>
      LocalStore(await SharedPreferences.getInstance());

  static const _onboarding = 'onboarding_complete';
  static const _theme = 'theme_mode';
  static const _city = 'selected_city';
  static const _ideaDraft = 'idea_draft';
  static const _savedSearches = 'saved_searches';
  static const _savedNews = 'saved_news';
  static const _notifPush = 'notif_push';
  static const _notifEmail = 'notif_email';
  static const _locationShare = 'location_share';
  static const _profilePublic = 'profile_public';

  bool get onboardingComplete => _prefs.getBool(_onboarding) ?? false;
  Future<void> setOnboardingComplete(bool v) => _prefs.setBool(_onboarding, v);

  String get themeMode => _prefs.getString(_theme) ?? 'system';
  Future<void> setThemeMode(String v) => _prefs.setString(_theme, v);

  String get city => _prefs.getString(_city) ?? 'کرج';
  Future<void> setCity(String v) => _prefs.setString(_city, v);

  Map<String, dynamic>? get ideaDraft {
    final raw = _prefs.getString(_ideaDraft);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveIdeaDraft(Map<String, dynamic> draft) =>
      _prefs.setString(_ideaDraft, jsonEncode(draft));
  Future<void> clearIdeaDraft() => _prefs.remove(_ideaDraft);

  List<String> get savedSearches =>
      _prefs.getStringList(_savedSearches) ?? const [];
  Future<void> addSavedSearch(String q) async {
    if (q.trim().isEmpty) return;
    final list = [...savedSearches];
    list.remove(q);
    list.insert(0, q);
    await _prefs.setStringList(_savedSearches, list.take(8).toList());
  }

  bool get notifPush => _prefs.getBool(_notifPush) ?? true;
  Future<void> setNotifPush(bool v) => _prefs.setBool(_notifPush, v);

  bool get notifEmail => _prefs.getBool(_notifEmail) ?? false;
  Future<void> setNotifEmail(bool v) => _prefs.setBool(_notifEmail, v);

  bool get locationShare => _prefs.getBool(_locationShare) ?? true;
  Future<void> setLocationShare(bool v) => _prefs.setBool(_locationShare, v);

  bool get profilePublic => _prefs.getBool(_profilePublic) ?? true;
  Future<void> setProfilePublic(bool v) => _prefs.setBool(_profilePublic, v);

  Set<String> get savedNews =>
      (_prefs.getStringList(_savedNews) ?? const []).toSet();
  bool isNewsSaved(String id) => savedNews.contains(id);
  Future<void> toggleSavedNews(String id) async {
    final set = savedNews;
    if (!set.add(id)) set.remove(id);
    await _prefs.setStringList(_savedNews, set.toList());
  }

  Future<void> clear() async {
    await _prefs.remove(_onboarding);
    await _prefs.remove(_city);
    await _prefs.remove(_ideaDraft);
  }
}

/// Sensitive tokens with graceful fallback (desktop/web secure storage can be
/// unavailable in some environments).
class TokenStore {
  TokenStore();
  static const _access = 'hamafza_access_token';
  static const _refresh = 'hamafza_refresh_token';

  String? accessToken;
  String? refreshToken;

  final FlutterSecureStorage _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  Future<void> load() async {
    try {
      accessToken = await _secure.read(key: _access);
      refreshToken = await _secure.read(key: _refresh);
    } catch (e) {
      debugPrint('secure storage unavailable: $e');
      final prefs = await SharedPreferences.getInstance();
      accessToken = prefs.getString(_access);
      refreshToken = prefs.getString(_refresh);
    }
  }

  Future<void> save(String access, String refresh) async {
    accessToken = access;
    refreshToken = refresh;
    try {
      await _secure.write(key: _access, value: access);
      await _secure.write(key: _refresh, value: refresh);
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_access, access);
      await prefs.setString(_refresh, refresh);
    }
  }

  Future<void> clear() async {
    accessToken = null;
    refreshToken = null;
    try {
      await _secure.delete(key: _access);
      await _secure.delete(key: _refresh);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_access);
    await prefs.remove(_refresh);
  }

  bool get hasSession => (accessToken?.isNotEmpty ?? false);
}
