import 'package:flutter/foundation.dart';

import '../constants.dart';
import '../models/models.dart';
import '../services/db_helper.dart';

/// 风格模板状态：内置 4 种 + 用户自定义。
///
/// 模板选择标识：内置模板用 `builtin_<index>`，自定义模板用 `custom_<id>`。
class TemplateProvider extends ChangeNotifier {
  List<StyleTemplate> customs = [];
  bool loaded = false;

  Future<void> load() async {
    customs = await DbHelper.instance.getTemplates();
    loaded = true;
    notifyListeners();
  }

  int get builtinCount => kBuiltinStyles.length;

  String builtinName(int index) => kBuiltinStyles[index].name;

  String builtinContent(int index) => kBuiltinStyles[index].content;

  /// 根据标识解析 (名称, 内容)，找不到时回退到第一个内置风格。
  ({String key, String name, String content}) resolve(String? key) {
    if (key != null) {
      if (key.startsWith('builtin_')) {
        final index = int.tryParse(key.substring(8));
        if (index != null && index >= 0 && index < builtinCount) {
          return (
            key: key,
            name: builtinName(index),
            content: builtinContent(index),
          );
        }
      } else if (key.startsWith('custom_')) {
        final id = int.tryParse(key.substring(7));
        for (final t in customs) {
          if (t.id == id) {
            return (key: key, name: t.name, content: t.content);
          }
        }
      }
    }
    return (
      key: 'builtin_0',
      name: kBuiltinStyles[0].name,
      content: kBuiltinStyles[0].content,
    );
  }

  Future<int> add(String name, String content) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = await DbHelper.instance.insertTemplate(
      StyleTemplate(name: name, content: content, updatedAt: now),
    );
    await load();
    return id;
  }

  Future<void> update(int id, String name, String content) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await DbHelper.instance.updateTemplate(
      StyleTemplate(id: id, name: name, content: content, updatedAt: now),
    );
    await load();
  }

  Future<void> delete(int id) async {
    await DbHelper.instance.deleteTemplate(id);
    await load();
  }
}
