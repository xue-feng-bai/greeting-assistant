import 'package:flutter/foundation.dart';

import '../constants.dart';
import '../services/diagnostic_logger.dart';
import '../services/llm_service.dart';
import '../services/settings_service.dart';

/// LLM 配置状态。
class SettingsProvider extends ChangeNotifier {
  String baseUrl = kDefaultBaseUrl;
  String model = kDefaultModel;
  bool hasApiKey = false;
  bool loaded = false;

  /// 测试连接状态：null=未测试，''=测试中，'ok'=成功，其余=错误信息。
  String? testStatus;

  Future<void> load() async {
    final svc = SettingsService.instance;
    baseUrl = await svc.getBaseUrl();
    model = await svc.getModel();
    hasApiKey = (await svc.getApiKey())?.isNotEmpty ?? false;
    loaded = true;
    DiagnosticLogger.instance.info('settings.loaded', {
      'endpoint': _safeEndpoint(baseUrl),
      'model': model,
      'has_api_key': hasApiKey,
    });
    notifyListeners();
  }

  Future<void> save({
    required String baseUrl,
    required String model,
    required String apiKey,
  }) async {
    final svc = SettingsService.instance;
    this.baseUrl = baseUrl.trim();
    this.model = model.trim();
    await svc.setBaseUrl(this.baseUrl);
    await svc.setModel(this.model);
    if (apiKey.isNotEmpty) {
      await svc.setApiKey(apiKey.trim());
    }
    hasApiKey = (await svc.getApiKey())?.isNotEmpty ?? false;
    DiagnosticLogger.instance.info('settings.saved', {
      'endpoint': _safeEndpoint(this.baseUrl),
      'model': this.model,
      'has_api_key': hasApiKey,
      'user_key_supplied': apiKey.isNotEmpty,
    });
    notifyListeners();
  }

  /// 测试连接。[apiKeyOverride] 为输入框中尚未保存的 Key。
  Future<void> testConnection({String? apiKeyOverride}) async {
    final stopwatch = Stopwatch()..start();
    DiagnosticLogger.instance.info('settings.connection_test.start', {
      'endpoint': _safeEndpoint(baseUrl),
      'model': model,
    });
    testStatus = '';
    notifyListeners();
    final key = apiKeyOverride?.isNotEmpty == true
        ? apiKeyOverride!.trim()
        : await SettingsService.instance.getApiKey() ?? '';
    if (key.isEmpty) {
      testStatus = '请先填写 API Key';
      DiagnosticLogger.instance.warning('settings.connection_test.rejected', {
        'reason': 'missing_api_key',
      });
      notifyListeners();
      return;
    }
    final error = await LlmService.instance.testConnection(
      baseUrl: baseUrl,
      apiKey: key,
      model: model,
    );
    testStatus = error ?? 'ok';
    DiagnosticLogger.instance.info('settings.connection_test.completed', {
      'success': error == null,
      'elapsed_ms': stopwatch.elapsedMilliseconds,
    });
    notifyListeners();
  }

  String _safeEndpoint(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null || uri.host.isEmpty) return '<invalid-url>';
    return '${uri.scheme}://${uri.host}${uri.path}';
  }
}
