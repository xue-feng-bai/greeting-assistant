import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/db_helper.dart';
import '../services/settings_service.dart';

/// 简历列表状态，记录「最近使用的简历」。
class ResumeProvider extends ChangeNotifier {
  List<Resume> resumes = [];
  int? lastUsedId;
  bool loaded = false;

  Future<void> load() async {
    resumes = await DbHelper.instance.getResumes();
    lastUsedId = await SettingsService.instance.getLastResumeId();
    // 最近使用的简历可能已被删除
    if (lastUsedId != null && !resumes.any((r) => r.id == lastUsedId)) {
      lastUsedId = resumes.isEmpty ? null : resumes.first.id;
    }
    loaded = true;
    notifyListeners();
  }

  /// 默认选中的简历：优先最近使用，其次列表第一份。
  Resume? get defaultResume {
    if (resumes.isEmpty) return null;
    if (lastUsedId != null) {
      for (final r in resumes) {
        if (r.id == lastUsedId) return r;
      }
    }
    return resumes.first;
  }

  Resume? byId(int? id) {
    if (id == null) return null;
    for (final r in resumes) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<int> add(String name, String content) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = await DbHelper.instance.insertResume(
      Resume(name: name, content: content, updatedAt: now),
    );
    await markUsed(id);
    await load();
    return id;
  }

  Future<void> update(int id, String name, String content) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await DbHelper.instance.updateResume(
      Resume(id: id, name: name, content: content, updatedAt: now),
    );
    await load();
  }

  Future<void> delete(int id) async {
    await DbHelper.instance.deleteResume(id);
    await load();
  }

  Future<void> markUsed(int id) async {
    lastUsedId = id;
    await SettingsService.instance.setLastResumeId(id);
    notifyListeners();
  }
}
