/// 组装首次生成的 user 消息。
///
/// 系统提示词专注角色和判断原则；这里传入本次任务数据、
/// 补充要求和两个版本的稳定输出协议。
String buildGreetingPrompt({
  required String jd,
  required String resume,
  required String extra,
}) {
  final extraText = extra.trim().isEmpty ? '无' : extra.trim();
  return '''
请根据以下信息生成两个明显不同的打招呼语版本。

岗位 JD：
${jd.trim()}

求职者简历：
${resume.trim()}

补充要求：$extraText

招聘 App 的会话列表通常只展示开头约 20 个字。请再次检查两个版本的前 20 个字，确保最强的真实匹配证据已经出现，没有被问候、姓名或求职意愿占用。

严格只按以下格式输出，不要标题、序号、解释或其他内容：
<variant>第一个版本正文</variant>
<variant>第二个版本正文</variant>''';
}

/// 实际使用 system + user 两条消息。
/// user 消息始终非空，兼容 MiniMax 等 OpenAI 兼容接口。
List<Map<String, String>> buildInitialGreetingMessages({
  required String systemPrompt,
  required String userPrompt,
}) => [
  {'role': 'system', 'content': systemPrompt.trim()},
  {'role': 'user', 'content': userPrompt.trim()},
];

/// 从模型输出中取出两个版本。
/// 兼容规范 `variant` 标签格式、中文「版本/方案」标题和空行分隔。
List<String> parseGreetingVariants(String raw) {
  final text = raw.trim();
  final tagged =
      RegExp(r'<variant>\s*([\s\S]*?)\s*</variant>', caseSensitive: false)
          .allMatches(text)
          .map((match) => match.group(1)!.trim())
          .where((v) => v.isNotEmpty)
          .toList();
  if (tagged.length >= 2) return tagged.take(2).toList();

  final withoutHeadings = text
      .replaceAll(RegExp(r'\s*【?(?:版本|方案)\s*[A-Ba-b一二12]】?\s*[:：]?\s*'), '\n\n')
      .trim();
  final paragraphs = withoutHeadings
      .split(RegExp(r'\n\s*\n+'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();
  if (paragraphs.length >= 2) return paragraphs.take(2).toList();
  return text.isEmpty ? const [] : [text];
}

String formatGreetingVariants(List<String> variants) {
  if (variants.isEmpty) return '';
  return [
    for (var i = 0; i < variants.length; i++) '方案${i + 1}：${variants[i]}',
  ].join('\n\n');
}

/// 生成 JD 摘要（历史记录用）：压缩空白后截取前 60 字。
String summarizeJd(String jd, {int maxLength = 60}) {
  final flat = jd.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (flat.length <= maxLength) return flat;
  return '${flat.substring(0, maxLength)}…';
}
