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

/// 自定义风格模板数据模型（内置模板见 constants.dart）。
class StyleTemplate {
  final int? id;
  final String name;

  /// Prompt 模板文本。若包含 {jd}/{resume} 变量则作为完整模板使用，
  /// 否则作为风格要求填入内置 system prompt 的 {style} 占位。
  final String content;
  final int updatedAt;

  const StyleTemplate({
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

  factory StyleTemplate.fromMap(Map<String, Object?> map) => StyleTemplate(
    id: map['id'] as int?,
    name: map['name'] as String,
    content: map['content'] as String,
    updatedAt: map['updated_at'] as int,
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
  final String styleName;
  final String result;

  const HistoryRecord({
    this.id,
    required this.createdAt,
    required this.jdSummary,
    required this.resumeName,
    required this.styleName,
    required this.result,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'created_at': createdAt,
    'jd_summary': jdSummary,
    'resume_name': resumeName,
    'style_name': styleName,
    'result': result,
  };

  factory HistoryRecord.fromMap(Map<String, Object?> map) => HistoryRecord(
    id: map['id'] as int?,
    createdAt: map['created_at'] as int,
    jdSummary: map['jd_summary'] as String,
    resumeName: map['resume_name'] as String,
    styleName: map['style_name'] as String,
    result: map['result'] as String,
  );
}
