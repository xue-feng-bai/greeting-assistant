import 'package:flutter/foundation.dart';

import '../constants.dart';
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
    notifyListeners();
  }

  /// 测试连接。[apiKeyOverride] 为输入框中尚未保存的 Key。
  Future<void> testConnection({String? apiKeyOverride}) async {
    testStatus = '';
    notifyListeners();
    final key = apiKeyOverride?.isNotEmpty == true
        ? apiKeyOverride!.trim()
        : await SettingsService.instance.getApiKey() ?? '';
    if (key.isEmpty) {
      testStatus = '请先填写 API Key';
      notifyListeners();
      return;
    }
    final error = await LlmService.instance.testConnection(
      baseUrl: baseUrl,
      apiKey: key,
      model: model,
    );
    testStatus = error ?? 'ok';
    notifyListeners();
  }
}
