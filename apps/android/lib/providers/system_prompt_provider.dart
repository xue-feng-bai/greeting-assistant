import 'package:flutter/foundation.dart';

import '../constants.dart';
import '../models/models.dart';
import '../services/db_helper.dart';

/// 系统提示词状态：内置推荐项 + 用户自定义项。
class SystemPromptProvider extends ChangeNotifier {
  List<SystemPrompt> customs = [];
  bool loaded = false;

  Future<void> load() async {
    customs = await DbHelper.instance.getSystemPrompts();
    loaded = true;
    notifyListeners();
  }

  int get builtinCount => kBuiltinSystemPrompts.length;

  String builtinName(int index) => kBuiltinSystemPrompts[index].name;

  String builtinContent(int index) => kBuiltinSystemPrompts[index].content;

  ({String key, String name, String content}) resolve(String? key) {
    if (key != null && key.startsWith('builtin_')) {
      final index = int.tryParse(key.substring(8));
      if (index != null && index >= 0 && index < builtinCount) {
        return (
          key: key,
          name: builtinName(index),
          content: builtinContent(index),
        );
      }
    }
    if (key != null && key.startsWith('custom_')) {
      final id = int.tryParse(key.substring(7));
      for (final prompt in customs) {
        if (prompt.id == id) {
          return (key: key, name: prompt.name, content: prompt.content);
        }
      }
    }
    return (key: 'builtin_0', name: builtinName(0), content: builtinContent(0));
  }

  Future<int> add(String name, String content) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = await DbHelper.instance.insertSystemPrompt(
      SystemPrompt(name: name, content: content, updatedAt: now),
    );
    await load();
    return id;
  }

  Future<void> update(int id, String name, String content) async {
    await DbHelper.instance.updateSystemPrompt(
      SystemPrompt(
        id: id,
        name: name,
        content: content,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    await load();
  }

  Future<void> delete(int id) async {
    await DbHelper.instance.deleteSystemPrompt(id);
    await load();
  }
}
