/// 简历数据模型。
class Resume {
  final int? id;
  final String name;
  final String content;
  final int updatedAt;

  const Resume({
    this.id,
    required this.name,
    required this.content,
    required this.updatedAt,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'content': content,
    'updated_at': updatedAt,
  };

  factory Resume.fromMap(Map<String, Object?> map) => Resume(
    id: map['id'] as int?,
    name: map['name'] as String,
    content: map['content'] as String,
    updatedAt: map['updated_at'] as int,
  );

  Resume copyWith({int? id, String? name, String? content, int? updatedAt}) =>
      Resume(
        id: id ?? this.id,
        name: name ?? this.name,
        content: content ?? this.content,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// 用户自定义的系统提示词。
class SystemPrompt {
  final int? id;
  final String name;
  final String content;
  final int updatedAt;

  const SystemPrompt({
    this.id,
    required this.name,
    required this.content,
    required this.updatedAt,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'content': content,
    'updated_at': updatedAt,
  };

  factory SystemPrompt.fromMap(Map<String, Object?> map) => SystemPrompt(
    id: map['id'] as int?,
    name: map['name'] as String,
    content: map['content'] as String,
    updatedAt: map['updated_at'] as int,
  );
}

/// 历史记录数据模型。
class HistoryRecord {
  final int? id;
  final int createdAt;

  /// 岗位 JD 摘要（取识别文本前若干字）。
  final String jdSummary;
  final String resumeName;
  final String promptName;
  final String result;
  final String? jobTitle;
  final String? jobSummary;
  final String? companyName;
  final String? recruiterName;
  final String summaryStatus;

  const HistoryRecord({
    this.id,
    required this.createdAt,
    required this.jdSummary,
    required this.resumeName,
    required this.promptName,
    required this.result,
    this.jobTitle,
    this.jobSummary,
    this.companyName,
    this.recruiterName,
    this.summaryStatus = 'pending',
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'created_at': createdAt,
    'jd_summary': jdSummary,
    'resume_name': resumeName,
    // 沿用旧列名，避免已有用户数据做破坏性迁移。
    'style_name': promptName,
    'result': result,
    'job_title': jobTitle,
    'job_summary': jobSummary,
    'company_name': companyName,
    'recruiter_name': recruiterName,
    'summary_status': summaryStatus,
  };

  factory HistoryRecord.fromMap(Map<String, Object?> map) => HistoryRecord(
    id: map['id'] as int?,
    createdAt: map['created_at'] as int,
    jdSummary: map['jd_summary'] as String,
    resumeName: map['resume_name'] as String,
    promptName: map['style_name'] as String,
    result: map['result'] as String,
    jobTitle: map['job_title'] as String?,
    jobSummary: map['job_summary'] as String?,
    companyName: map['company_name'] as String?,
    recruiterName: map['recruiter_name'] as String?,
    summaryStatus: (map['summary_status'] as String?) ?? 'legacy',
  );
}
