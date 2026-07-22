import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';

/// 配置回落（纯函数，便于单元测试）：
/// 用户手动保存的值优先 → 编译期内置值 → 兜底默认值。
String resolveConfig(String? userValue, String builtinValue, String fallback) {
  if (userValue != null && userValue.isNotEmpty) return userValue;
  if (builtinValue.isNotEmpty) return builtinValue;
  return fallback;
}

/// 应用设置存储：
/// - API Key 存 flutter_secure_storage（系统安全区）
/// - Base URL / 模型 / 最近使用简历 / 引导标记 存 shared_preferences
/// - 编译期可通过 --dart-define 内置 LLM 默认配置（打包脚本从 .env 注入，
///   源码中不出现明文），用户未手动配置时回落到内置值，开箱即用。
class SettingsService {
  SettingsService._();
  static final SettingsService instance = SettingsService._();

  static const _kApiKey = 'api_key';
  static const _kBaseUrl = 'base_url';
  static const _kModel = 'model';
  static const _kLastResumeId = 'last_resume_id';
  static const _kOnboardingShown = 'onboarding_shown';
  static const _kSelectedSystemPrompt = 'selected_system_prompt';

  /// 编译期内置配置（--dart-define=LLM_API_KEY / LLM_BASE_URL / LLM_MODEL）。
  static const String _builtinApiKey = String.fromEnvironment(
    'LLM_API_KEY',
    defaultValue: '',
  );
  static const String _builtinBaseUrl = String.fromEnvironment(
    'LLM_BASE_URL',
    defaultValue: '',
  );
  static const String _builtinModel = String.fromEnvironment(
    'LLM_MODEL',
    defaultValue: '',
  );

  final _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  /// 是否存在编译期内置 Key（开箱即用）。
  bool get hasBuiltinApiKey => _builtinApiKey.isNotEmpty;

  /// 有效 API Key：用户手动保存的优先，其次编译期内置值。
  Future<String?> getApiKey() async {
    final userKey = await _secure.read(key: _kApiKey);
    if (userKey != null && userKey.isNotEmpty) return userKey;
    return _builtinApiKey.isNotEmpty ? _builtinApiKey : null;
  }

  /// 用户是否手动保存过 Key（用于设置页决定回显明文还是显示内置状态）。
  Future<bool> hasUserApiKey() async {
    final key = await _secure.read(key: _kApiKey);
    return key != null && key.isNotEmpty;
  }

  Future<void> setApiKey(String key) async {
    if (key.isEmpty) {
      await _secure.delete(key: _kApiKey);
    } else {
      await _secure.write(key: _kApiKey, value: key);
    }
  }

  Future<String> getBaseUrl() async {
    final userValue = (await SharedPreferences.getInstance()).getString(
      _kBaseUrl,
    );
    return resolveConfig(userValue, _builtinBaseUrl, kDefaultBaseUrl);
  }

  Future<void> setBaseUrl(String url) async =>
      (await SharedPreferences.getInstance()).setString(_kBaseUrl, url);

  Future<String> getModel() async {
    final userValue = (await SharedPreferences.getInstance()).getString(
      _kModel,
    );
    return resolveConfig(userValue, _builtinModel, kDefaultModel);
  }

  Future<void> setModel(String model) async =>
      (await SharedPreferences.getInstance()).setString(_kModel, model);

  Future<int?> getLastResumeId() async =>
      (await SharedPreferences.getInstance()).getInt(_kLastResumeId);

  Future<void> setLastResumeId(int id) async =>
      (await SharedPreferences.getInstance()).setInt(_kLastResumeId, id);

  Future<bool> isOnboardingShown() async =>
      (await SharedPreferences.getInstance()).getBool(_kOnboardingShown) ??
      false;

  Future<void> setOnboardingShown() async =>
      (await SharedPreferences.getInstance()).setBool(_kOnboardingShown, true);

  Future<String> getSelectedSystemPromptKey() async =>
      (await SharedPreferences.getInstance()).getString(
        _kSelectedSystemPrompt,
      ) ??
      'builtin_0';

  Future<void> setSelectedSystemPromptKey(String key) async =>
      (await SharedPreferences.getInstance()).setString(
        _kSelectedSystemPrompt,
        key,
      );

  // ---------- 悬浮球 ----------

  static const _kFloatingBallEnabled = 'floating_ball_enabled';

  /// 悬浮球开关状态（持久化；App 重启后据此恢复）。
  Future<bool> isFloatingBallEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_kFloatingBallEnabled) ??
      false;

  Future<void> setFloatingBallEnabled(bool enabled) async =>
      (await SharedPreferences.getInstance()).setBool(
        _kFloatingBallEnabled,
        enabled,
      );
}
