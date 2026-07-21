import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';

/// 应用设置存储：
/// - API Key 存 flutter_secure_storage（系统安全区）
/// - Base URL / 模型 / 最近使用简历 / 引导标记 存 shared_preferences
class SettingsService {
  SettingsService._();
  static final SettingsService instance = SettingsService._();

  static const _kApiKey = 'api_key';
  static const _kBaseUrl = 'base_url';
  static const _kModel = 'model';
  static const _kLastResumeId = 'last_resume_id';
  static const _kOnboardingShown = 'onboarding_shown';

  final _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Future<String?> getApiKey() => _secure.read(key: _kApiKey);

  Future<void> setApiKey(String key) async {
    if (key.isEmpty) {
      await _secure.delete(key: _kApiKey);
    } else {
      await _secure.write(key: _kApiKey, value: key);
    }
  }

  Future<String> getBaseUrl() async =>
      (await SharedPreferences.getInstance()).getString(_kBaseUrl) ??
      kDefaultBaseUrl;

  Future<void> setBaseUrl(String url) async =>
      (await SharedPreferences.getInstance()).setString(_kBaseUrl, url);

  Future<String> getModel() async =>
      (await SharedPreferences.getInstance()).getString(_kModel) ??
      kDefaultModel;

  Future<void> setModel(String model) async =>
      (await SharedPreferences.getInstance()).setString(_kModel, model);

  Future<int?> getLastResumeId() async =>
      (await SharedPreferences.getInstance()).getInt(_kLastResumeId);

  Future<void> setLastResumeId(int id) async =>
      (await SharedPreferences.getInstance()).setInt(_kLastResumeId, id);

  Future<bool> isOnboardingShown() async =>
      (await SharedPreferences.getInstance())
          .getBool(_kOnboardingShown) ??
      false;

  Future<void> setOnboardingShown() async =>
      (await SharedPreferences.getInstance())
          .setBool(_kOnboardingShown, true);

  // ---------- 悬浮球 ----------

  static const _kFloatingBallEnabled = 'floating_ball_enabled';

  /// 悬浮球开关状态（持久化；App 重启后据此恢复）。
  Future<bool> isFloatingBallEnabled() async =>
      (await SharedPreferences.getInstance())
          .getBool(_kFloatingBallEnabled) ??
      false;

  Future<void> setFloatingBallEnabled(bool enabled) async =>
      (await SharedPreferences.getInstance())
          .setBool(_kFloatingBallEnabled, enabled);
}
