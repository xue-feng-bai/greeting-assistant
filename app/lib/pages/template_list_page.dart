import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/template_provider.dart';
import 'template_edit_page.dart';

/// 风格模板页：内置 4 种（不可删，可复制修改）+ 自定义模板。
class TemplateListPage extends StatelessWidget {
  const TemplateListPage({super.key});

  Future<void> _confirmDelete(BuildContext context, StyleTemplate t) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除模板'),
        content: Text('确定删除自定义模板「${t.name}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted && t.id != null) {
      await context.read<TemplateProvider>().delete(t.id!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TemplateProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('风格模板')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Text('内置风格',
                style: Theme.of(context).textTheme.titleSmall),
          ),
          for (var i = 0; i < provider.builtinCount; i++)
            Card(
              child: ListTile(
                leading: const Icon(Icons.style_outlined),
                title: Text(provider.builtinName(i)),
                subtitle: Text(provider.builtinContent(i)),
                trailing: TextButton(
                  child: const Text('复制修改'),
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(
                    builder: (_) => TemplateEditPage(
                      initialName: '${provider.builtinName(i)}-自定义',
                      initialContent: provider.builtinContent(i),
                    ),
                  )),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Text('自定义模板',
                style: Theme.of(context).textTheme.titleSmall),
          ),
          if (provider.customs.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: Text('还没有自定义模板\n模板支持变量 {jd}（岗位描述）和 {resume}（简历内容）',
                    textAlign: TextAlign.center),
              ),
            )
          else
            for (final t in provider.customs)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.tune),
                  title: Text(t.name),
                  subtitle: Text(
                    t.content,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) async {
                      if (action == 'edit') {
                        await Navigator.of(context)
                            .push(MaterialPageRoute<void>(
                          builder: (_) => TemplateEditPage(template: t),
                        ));
                      } else if (action == 'delete') {
                        await _confirmDelete(context, t);
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'edit', child: Text('编辑')),
                      PopupMenuItem(value: 'delete', child: Text('删除')),
                    ],
                  ),
                  onTap: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => TemplateEditPage(template: t),
                  )),
                ),
              ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const TemplateEditPage(),
        )),
        icon: const Icon(Icons.add),
        label: const Text('新建模板'),
      ),
    );
  }
}
