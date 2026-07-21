import 'package:dio/dio.dart';

/// 部分推理模型（如 MiniMax-M3）会把思考过程放在
/// `<think>...</think>` 后再返回正文。App 只展示和复制最终答案。
String normalizeLlmContent(String raw) {
  return raw
      .replaceFirst(
        RegExp(r'^\s*<think>[\s\S]*?</think>\s*', caseSensitive: false),
        '',
      )
      .trim();
}

/// LLM 调用异常，携带可读错误信息。
class LlmException implements Exception {
  final String message;
  const LlmException(this.message);

  @override
  String toString() => message;
}

/// OpenAI 兼容接口（POST /chat/completions）直连服务。
/// 兼容 DeepSeek / Kimi / 通义 / OpenAI 等服务商。
class LlmService {
  LlmService._();
  static final LlmService instance = LlmService._();

  Dio _buildDio(String baseUrl) => Dio(
    BaseOptions(
      baseUrl: baseUrl.endsWith('/')
          ? baseUrl.substring(0, baseUrl.length - 1)
          : baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
    ),
  );

  /// 发送对话请求，返回助手消息文本。
  ///
  /// [messages] 为 OpenAI 格式的 `[{'role': ..., 'content': ...}]`。
  Future<String> chat({
    required String baseUrl,
    required String apiKey,
    required String model,
    required List<Map<String, String>> messages,
    double temperature = 0.7,
  }) async {
    try {
      final response = await _buildDio(baseUrl).post<Map<String, dynamic>>(
        '/chat/completions',
        data: {
          'model': model,
          'messages': messages,
          'temperature': temperature,
        },
        options: Options(headers: {'Authorization': 'Bearer $apiKey'}),
      );
      final data = response.data;
      final rawContent = data?['choices']?[0]?['message']?['content']
          ?.toString();
      final content = rawContent == null
          ? null
          : normalizeLlmContent(rawContent);
      if (content == null || content.isEmpty) {
        throw const LlmException('接口返回内容为空，请检查模型名称是否正确');
      }
      return content;
    } on DioException catch (e) {
      throw LlmException(_readableError(e));
    }
  }

  /// 测试连接：发一条极短消息验证配置可用。
  /// 返回 null 表示成功，否则返回错误信息。
  Future<String?> testConnection({
    required String baseUrl,
    required String apiKey,
    required String model,
  }) async {
    try {
      await chat(
        baseUrl: baseUrl,
        apiKey: apiKey,
        model: model,
        messages: [
          {'role': 'user', 'content': '你好，回复一个字即可'},
        ],
      );
      return null;
    } on LlmException catch (e) {
      return e.message;
    }
  }

  String _readableError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return '请求超时（30 秒），请检查网络或 Base URL 是否正确';
      case DioExceptionType.connectionError:
        return '网络连接失败，请检查网络或 Base URL 是否正确';
      default:
        break;
    }
    final status = e.response?.statusCode;
    final body = e.response?.data?.toString() ?? '';
    final snippet = body.length > 200 ? '${body.substring(0, 200)}…' : body;
    switch (status) {
      case 400:
        return '请求参数错误（HTTP 400）：$snippet';
      case 401:
        return 'API Key 无效或已过期（HTTP 401）：$snippet';
      case 402:
        return '账户余额不足（HTTP 402）：$snippet';
      case 403:
        return '没有访问权限（HTTP 403）：$snippet';
      case 404:
        return '接口地址不存在（HTTP 404），请检查 Base URL 与模型名称：$snippet';
      case 429:
        return '请求过于频繁或额度受限（HTTP 429）：$snippet';
      default:
        if (status != null) {
          return '请求失败（HTTP $status）：$snippet';
        }
        return '请求失败：${e.message ?? '未知错误'}';
    }
  }
}
