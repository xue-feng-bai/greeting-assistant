import 'package:flutter_test/flutter_test.dart';
import 'package:greeting_assistant/services/settings_service.dart';

void main() {
  group('内置配置回落 resolveConfig', () {
    test('用户手动值优先于内置值', () {
      expect(resolveConfig('user', 'builtin', 'fallback'), 'user');
    });

    test('用户值为 null 时回落到内置值', () {
      expect(resolveConfig(null, 'builtin', 'fallback'), 'builtin');
    });

    test('用户值为空串时回落到内置值', () {
      expect(resolveConfig('', 'builtin', 'fallback'), 'builtin');
    });

    test('用户值与内置值都为空时回落到兜底默认值', () {
      expect(resolveConfig(null, '', 'fallback'), 'fallback');
      expect(resolveConfig('', '', 'fallback'), 'fallback');
    });
  });
}
