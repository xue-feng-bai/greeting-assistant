import 'package:flutter_test/flutter_test.dart';
import 'package:greeting_assistant/services/diagnostic_logger.dart';

void main() {
  test('诊断日志脱敏 API Key 与正文类字段', () {
    final result =
        sanitizeDiagnosticValue({
              'api_key': 'secret-value',
              'request_body': 'private request',
              'resume_text': '个人简历正文',
              'model': 'MiniMax-M3',
              'elapsed_ms': 1234,
            })
            as Map;

    expect(result['api_key'], '<redacted:12>');
    expect(result['request_body'], startsWith('<redacted:'));
    expect(result['resume_text'], startsWith('<redacted:'));
    expect(result['model'], 'MiniMax-M3');
    expect(result['elapsed_ms'], 1234);
  });

  test('诊断日志清理错误文本中的 Bearer 与 sk 密钥', () {
    final result =
        sanitizeDiagnosticValue(
              'Authorization: Bearer abcdef123456, key=sk-abcdefghijk123456',
            )
            as String;

    expect(result, isNot(contains('abcdef123456')));
    expect(result, isNot(contains('sk-abcdefghijk123456')));
    expect(result, contains('Bearer ***'));
    expect(result, contains('sk-***'));
  });
}
