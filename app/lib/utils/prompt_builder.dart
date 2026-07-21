import '../constants.dart';

/// 组装最终发给 LLM 的 Prompt。
///
/// - 自定义模板若包含 {jd} 或 {resume} 变量，则作为完整模板替换变量后使用；
/// - 否则（内置风格或不带变量的自定义模板）填入内置 system prompt 的 {style} 占位。
String buildGreetingPrompt({
  required String styleContent,
  required String jd,
  required String resume,
  required String extra,
}) {
  final extraText = extra.trim().isEmpty ? '' : '补充要求：${extra.trim()}';
  if (styleContent.contains('{jd}') || styleContent.contains('{resume}')) {
    return styleContent
        .replaceAll('{jd}', jd.trim())
        .replaceAll('{resume}', resume.trim())
        .replaceAll('{extra}', extraText);
  }
  return kSystemPromptTemplate
      .replaceAll('{jd}', jd.trim())
      .replaceAll('{resume}', resume.trim())
      .replaceAll('{style}', styleContent.trim())
      .replaceAll('{extra}', extraText);
}

/// 初次生成的 OpenAI 兼容消息。
///
/// Prompt 本身已包含角色、任务和全部上下文，作为 user 消息
/// 可同时兼容 MiniMax 等要求必须有非空 user content 的服务商。
List<Map<String, String>> buildInitialGreetingMessages(String prompt) => [
  {'role': 'user', 'content': prompt},
];

/// 生成 JD 摘要（历史记录用）：压缩空白后截取前 60 字。
String summarizeJd(String jd, {int maxLength = 60}) {
  final flat = jd.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (flat.length <= maxLength) return flat;
  return '${flat.substring(0, maxLength)}…';
}
