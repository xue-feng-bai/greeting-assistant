import 'dart:convert';

/// 从截图 OCR 文本中提取出的岗位结构化信息。
class JobMetadata {
  final String? jobTitle;
  final String? jobSummary;
  final String? companyName;
  final String? recruiterName;

  const JobMetadata({
    this.jobTitle,
    this.jobSummary,
    this.companyName,
    this.recruiterName,
  });
}

List<Map<String, String>> buildHistorySummaryMessages(String jd) => [
  {
    'role': 'system',
    'content': '''
你是招聘截图信息提取器。输入来自 BOSS 直聘或猎聘截图的 OCR 文本，可能混有按钮、导航、薪资、福利、推荐岗位和其他界面噪声。

请只提取有明确文字证据的信息，禁止根据常识、简历或上下文猜测：
- job_title：当前主岗位的准确名称，不要带薪资、城市或公司名。
- job_summary：用不超过 50 个中文字概括岗位方向和 1–2 个核心要求，不写求职者信息。
- company_name：当前岗位所属公司全称或截图中展示的公司名；不明确则为 null。
- recruiter_name：当前会话对应 HR 或猎头的姓名/称呼；不明确则为 null。不要把职位、公司或「招聘者」等界面标签当作姓名。

严格只返回一个 JSON 对象，不要 Markdown、解释或额外字段：
{"job_title":null,"job_summary":null,"company_name":null,"recruiter_name":null}''',
  },
  {'role': 'user', 'content': '请从以下 OCR 文本提取当前岗位信息：\n\n$jd'},
];

/// 兼容纯 JSON 与被 Markdown 代码块包裹的模型结果。
JobMetadata? parseJobMetadata(String raw) {
  final match = RegExp(r'\{[\s\S]*\}').firstMatch(raw.trim());
  if (match == null) return null;
  try {
    final value = jsonDecode(match.group(0)!);
    if (value is! Map<String, dynamic>) return null;
    String? read(String key, {int? maxLength}) {
      final rawValue = value[key];
      if (rawValue == null) return null;
      final text = rawValue.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      if (text.isEmpty || text.toLowerCase() == 'null' || text == '未知') {
        return null;
      }
      if (maxLength != null && text.length > maxLength) {
        return text.substring(0, maxLength);
      }
      return text;
    }

    final result = JobMetadata(
      jobTitle: read('job_title', maxLength: 50),
      jobSummary: read('job_summary', maxLength: 80),
      companyName: read('company_name', maxLength: 80),
      recruiterName: read('recruiter_name', maxLength: 40),
    );
    if (result.jobTitle == null &&
        result.jobSummary == null &&
        result.companyName == null &&
        result.recruiterName == null) {
      return null;
    }
    return result;
  } on FormatException {
    return null;
  }
}
