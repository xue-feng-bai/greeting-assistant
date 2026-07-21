import 'package:flutter_test/flutter_test.dart';
import 'package:greeting_assistant/constants.dart';
import 'package:greeting_assistant/utils/prompt_builder.dart';

void main() {
  test('内置风格填入 {style} 占位', () {
    final prompt = buildGreetingPrompt(
      styleContent: '措辞专业礼貌，突出经验匹配',
      jd: '招聘Java后端，3年经验',
      resume: '张三，5年Java经验',
      extra: '重点突出管理经验',
    );
    expect(prompt, contains(kSystemPromptTemplate.split('岗位JD：').first));
    expect(prompt, contains('招聘Java后端，3年经验'));
    expect(prompt, contains('张三，5年Java经验'));
    expect(prompt, contains('风格要求：措辞专业礼貌，突出经验匹配'));
    expect(prompt, contains('补充要求：重点突出管理经验'));
    expect(prompt, isNot(contains('{style}')));
    expect(prompt, isNot(contains('{jd}')));
    expect(prompt, isNot(contains('{resume}')));
  });

  test('无补充要求时 {extra} 置空', () {
    final prompt = buildGreetingPrompt(
      styleContent: '简洁直接',
      jd: 'jd',
      resume: 'resume',
      extra: '',
    );
    expect(prompt, isNot(contains('{extra}')));
    expect(prompt, isNot(contains('补充要求')));
  });

  test('初次生成使用非空 user 消息', () {
    final messages = buildInitialGreetingMessages('请生成打招呼语');
    expect(messages, hasLength(1));
    expect(messages.single['role'], 'user');
    expect(messages.single['content'], '请生成打招呼语');
  });

  test('自定义模板含 {jd}/{resume} 时作为完整模板替换', () {
    final prompt = buildGreetingPrompt(
      styleContent: '请根据 {jd} 和 {resume} 写一段幽默的打招呼语',
      jd: '岗位A',
      resume: '简历B',
      extra: '',
    );
    expect(prompt, '请根据 岗位A 和 简历B 写一段幽默的打招呼语');
  });

  test('JD 摘要压缩空白并截断', () {
    expect(summarizeJd('a\n\n  b\tc'), 'a b c');
    final long = 'x' * 100;
    final summary = summarizeJd(long);
    expect(summary.length, 61); // 60 字 + 省略号
    expect(summary.endsWith('…'), isTrue);
  });
}
