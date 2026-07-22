import 'package:flutter_test/flutter_test.dart';
import 'package:greeting_assistant/utils/prompt_builder.dart';

void main() {
  test('生成 prompt 包含任务数据与两版输出协议', () {
    final prompt = buildGreetingPrompt(
      styleContent: '措辞专业礼貌，突出经验匹配',
      jd: '招聘Java后端，3年经验',
      resume: '张三，5年Java经验',
      extra: '重点突出管理经验',
    );
    expect(prompt, contains('招聘Java后端，3年经验'));
    expect(prompt, contains('张三，5年Java经验'));
    expect(prompt, contains('表达风格：措辞专业礼貌，突出经验匹配'));
    expect(prompt, contains('补充要求：重点突出管理经验'));
    expect(RegExp(r'<variant>').allMatches(prompt), hasLength(2));
  });

  test('无补充要求时明确传入无', () {
    final prompt = buildGreetingPrompt(
      styleContent: '简洁直接',
      jd: 'jd',
      resume: 'resume',
      extra: '',
    );
    expect(prompt, contains('补充要求：无'));
  });

  test('首次生成使用 system + 非空 user 消息', () {
    final messages = buildInitialGreetingMessages(
      systemPrompt: '你是求职顾问',
      userPrompt: '请生成打招呼语',
    );
    expect(messages, hasLength(2));
    expect(messages.first['role'], 'system');
    expect(messages.last['role'], 'user');
    expect(messages.last['content'], isNotEmpty);
  });

  test('解析标准双版本格式', () {
    expect(
      parseGreetingVariants(
        '<variant>你好，我有五年Java经验。</variant>\n'
        '<variant>你好，看到这个岗位很想聊聊。</variant>',
      ),
      ['你好，我有五年Java经验。', '你好，看到这个岗位很想聊聊。'],
    );
  });

  test('兼容带方案标题的模型输出', () {
    expect(parseGreetingVariants('【方案一】\n第一版\n\n【方案二】\n第二版'), ['第一版', '第二版']);
  });

  test('JD 摘要压缩空白并截断', () {
    expect(summarizeJd('a\n\n  b\tc'), 'a b c');
    final summary = summarizeJd('x' * 100);
    expect(summary.length, 61);
    expect(summary.endsWith('…'), isTrue);
  });
}
