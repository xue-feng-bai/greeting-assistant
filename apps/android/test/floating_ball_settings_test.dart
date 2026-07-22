import 'package:flutter_test/flutter_test.dart';
import 'package:greeting_assistant/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('悬浮球开关持久化', () {
    test('默认关闭', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await SettingsService.instance.isFloatingBallEnabled(), isFalse);
    });

    test('开启后可读取，重启（重取实例）后仍保持', () async {
      SharedPreferences.setMockInitialValues({});
      await SettingsService.instance.setFloatingBallEnabled(true);
      expect(await SettingsService.instance.isFloatingBallEnabled(), isTrue);
      // 模拟重启：mock 存储保留键值，再次读取
      expect(await SettingsService.instance.isFloatingBallEnabled(), isTrue);
    });

    test('关闭后恢复默认', () async {
      SharedPreferences.setMockInitialValues({'floating_ball_enabled': true});
      await SettingsService.instance.setFloatingBallEnabled(false);
      expect(await SettingsService.instance.isFloatingBallEnabled(), isFalse);
    });
  });

  group('系统提示词选择持久化', () {
    test('默认使用内置推荐项', () async {
      SharedPreferences.setMockInitialValues({});
      expect(
        await SettingsService.instance.getSelectedSystemPromptKey(),
        'builtin_0',
      );
    });

    test('选择自定义提示词后可重新读取', () async {
      SharedPreferences.setMockInitialValues({});
      await SettingsService.instance.setSelectedSystemPromptKey('custom_7');
      expect(
        await SettingsService.instance.getSelectedSystemPromptKey(),
        'custom_7',
      );
    });
  });
}
