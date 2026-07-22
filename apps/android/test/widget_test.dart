import 'package:flutter_test/flutter_test.dart';
import 'package:greeting_assistant/constants.dart';
import 'package:greeting_assistant/utils/history_summary.dart';
import 'package:greeting_assistant/utils/prompt_builder.dart';

void main() {
  test('生成 prompt 包含任务数据与两版输出协议', () {
    final prompt = buildGreetingPrompt(
      jd: '招聘Java后端，3年经验',
      resume: '张三，5年Java经验',
      extra: '重点突出管理经验',
    );
    expect(prompt, contains('招聘Java后端，3年经验'));
    expect(prompt, contains('张三，5年Java经验'));
    expect(prompt, isNot(contains('表达风格')));
    expect(prompt, contains('前 20 个字'));
    expect(prompt, contains('补充要求：重点突出管理经验'));
    expect(RegExp(r'<variant>').allMatches(prompt), hasLength(2));
  });

  test('无补充要求时明确传入无', () {
    final prompt = buildGreetingPrompt(jd: 'jd', resume: 'resume', extra: '');
    expect(prompt, contains('补充要求：无'));
  });

  test('默认系统提示词约束前20字并禁止低信息开场', () {
    expect(kDefaultSystemPrompt, contains('前 20 字硬性规则'));
    expect(kDefaultSystemPrompt, contains('禁止用「您好」'));
    expect(kDefaultSystemPrompt, contains('可核验的匹配证据'));
  });

  test('岗位元数据提取 prompt 明确禁止猜测', () {
    final messages = buildHistorySummaryMessages('高级产品经理 字节跳动 HR李女士');
    expect(messages, hasLength(2));
    expect(messages.first['content'], contains('禁止根据常识'));
    expect(messages.first['content'], contains('job_title'));
    expect(messages.last['content'], contains('高级产品经理'));
  });

  test('解析岗位元数据 JSON 并保留空字段', () {
    final result = parseJobMetadata('''```json
{"job_title":"高级产品经理","job_summary":"负责 AI 产品规划","company_name":"示例科技","recruiter_name":null}
```''');
    expect(result?.jobTitle, '高级产品经理');
    expect(result?.companyName, '示例科技');
    expect(result?.recruiterName, isNull);
  });

  test('拒绝无效或全空的岗位元数据', () {
    expect(parseJobMetadata('不是 JSON'), isNull);
    expect(
      parseJobMetadata(
        '{"job_title":null,"job_summary":null,"company_name":null,"recruiter_name":null}',
      ),
      isNull,
    );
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
