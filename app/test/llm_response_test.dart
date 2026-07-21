import 'package:flutter_test/flutter_test.dart';
import 'package:greeting_assistant/services/llm_service.dart';

void main() {
  group('normalizeLlmContent', () {
    test('保留普通模型正文', () {
      expect(normalizeLlmContent('  你好，想跟您聊聊这个岗位。\n'), '你好，想跟您聊聊这个岗位。');
    });

    test('移除推理模型 think 标签及内容', () {
      const raw = '<think>\n这里是多行推理\n继续推理\n</think>\n\n最终打招呼语';
      expect(normalizeLlmContent(raw), '最终打招呼语');
    });

    test('think 标签不区分大小写', () {
      expect(normalizeLlmContent('<THINK>reasoning</THINK>answer'), 'answer');
    });
  });
}
