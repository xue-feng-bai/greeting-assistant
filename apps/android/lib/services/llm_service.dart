import 'package:dio/dio.dart';

import 'diagnostic_logger.dart';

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
  final String? requestId;
  const LlmException(this.message, {this.requestId});

  String get diagnosticMessage =>
      requestId == null ? message : '$message\n诊断编号：$requestId';

  @override
  String toString() => message;
}

/// 用户主动取消 LLM 请求，不作为接口故障展示。
class LlmCancelledException implements Exception {
  final String? requestId;
  const LlmCancelledException({this.requestId});
}

/// OpenAI 兼容接口（POST /chat/completions）直连服务。
/// 兼容 DeepSeek / Kimi / 通义 / OpenAI 等服务商。
class LlmService {
  LlmService._();
  static final LlmService instance = LlmService._();

  static const int connectTimeoutSeconds = 30;
  static const int sendTimeoutSeconds = 30;
  static const int receiveTimeoutSeconds = 120;

  Dio _buildDio(String baseUrl) => Dio(
    BaseOptions(
      baseUrl: baseUrl.endsWith('/')
          ? baseUrl.substring(0, baseUrl.length - 1)
          : baseUrl,
      connectTimeout: const Duration(seconds: connectTimeoutSeconds),
      receiveTimeout: const Duration(seconds: receiveTimeoutSeconds),
      sendTimeout: const Duration(seconds: sendTimeoutSeconds),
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
    String purpose = 'general',
    String? traceId,
    CancelToken? cancelToken,
  }) async {
    final logger = DiagnosticLogger.instance;
    final requestId = logger.nextId('llm');
    final stopwatch = Stopwatch()..start();
    final endpoint = _safeEndpoint(baseUrl);
    logger.info('llm.request.start', {
      'request_id': requestId,
      'trace_id': traceId,
      'purpose': purpose,
      'endpoint': endpoint,
      'model': model,
      'temperature': temperature,
      'message_count': messages.length,
      'message_roles': messages
          .map((item) => item['role'] ?? 'unknown')
          .toList(),
      'message_char_counts': messages
          .map((item) => item['content']?.length ?? 0)
          .toList(),
      'connect_timeout_seconds': connectTimeoutSeconds,
      'send_timeout_seconds': sendTimeoutSeconds,
      'receive_timeout_seconds': receiveTimeoutSeconds,
      'api_key_present': apiKey.isNotEmpty,
    });
    try {
      final response = await _buildDio(baseUrl).post<Map<String, dynamic>>(
        '/chat/completions',
        data: {
          'model': model,
          'messages': messages,
          'temperature': temperature,
        },
        options: Options(headers: {'Authorization': 'Bearer $apiKey'}),
        cancelToken: cancelToken,
      );
      final data = response.data;
      final rawContent = data?['choices']?[0]?['message']?['content']
          ?.toString();
      final content = rawContent == null
          ? null
          : normalizeLlmContent(rawContent);
      if (content == null || content.isEmpty) {
        logger.error(
          'llm.response.empty',
          fields: {
            'request_id': requestId,
            'trace_id': traceId,
            'purpose': purpose,
            'status_code': response.statusCode,
            'elapsed_ms': stopwatch.elapsedMilliseconds,
            'raw_content_chars': rawContent?.length ?? 0,
          },
        );
        throw LlmException('接口返回内容为空，请检查模型名称是否正确', requestId: requestId);
      }
      logger.info('llm.request.success', {
        'request_id': requestId,
        'trace_id': traceId,
        'purpose': purpose,
        'status_code': response.statusCode,
        'elapsed_ms': stopwatch.elapsedMilliseconds,
        'raw_content_chars': rawContent?.length ?? 0,
        'normalized_content_chars': content.length,
        'think_chars_removed': (rawContent?.length ?? 0) - content.length,
      });
      return content;
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) {
        logger.info('llm.request.cancelled', {
          'request_id': requestId,
          'trace_id': traceId,
          'purpose': purpose,
          'endpoint': endpoint,
          'model': model,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
        });
        throw LlmCancelledException(requestId: requestId);
      }
      final readable = _readableError(e);
      logger.error(
        'llm.request.failure',
        fields: {
          'request_id': requestId,
          'trace_id': traceId,
          'purpose': purpose,
          'endpoint': endpoint,
          'model': model,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
          'dio_type': e.type.name,
          'status_code': e.response?.statusCode,
          'provider_error_code': _providerErrorCode(e),
          'network_message': e.message,
        },
        error: e.error,
        stackTrace: e.stackTrace,
      );
      throw LlmException(readable, requestId: requestId);
    } on LlmException {
      rethrow;
    } catch (e, stack) {
      logger.error(
        'llm.request.unexpected_failure',
        fields: {
          'request_id': requestId,
          'trace_id': traceId,
          'purpose': purpose,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
        },
        error: e,
        stackTrace: stack,
      );
      rethrow;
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
        purpose: 'settings_connection_test',
      );
      return null;
    } on LlmException catch (e) {
      return e.diagnosticMessage;
    }
  }

  String _safeEndpoint(String baseUrl) {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || uri.host.isEmpty) return '<invalid-url>';
    final port = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$port${uri.path}';
  }

  String? _providerErrorCode(DioException exception) {
    final data = exception.response?.data;
    if (data is Map) {
      final error = data['error'];
      if (error is Map) {
        final code = error['code']?.toString();
        final type = error['type']?.toString();
        return [code, type].whereType<String>().join(' | ');
      }
      return data['code']?.toString();
    }
    return null;
  }

  String _readableError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
        return '连接超时（30 秒），请检查网络或 Base URL 是否正确';
      case DioExceptionType.receiveTimeout:
        return '模型响应超时（120 秒），请稍后重试或切换网络';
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
