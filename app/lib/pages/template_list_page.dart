import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/template_provider.dart';
import '../ui/ios.dart';
import 'template_edit_page.dart';

/// 风格模板页：内置 4 种（不可删，可复制修改）+ 自定义模板。
class TemplateListPage extends StatelessWidget {
  const TemplateListPage({super.key});

  Future<void> _confirmDelete(BuildContext context, StyleTemplate t) async {
    final confirmed = await showIosConfirm(
      context,
      title: '删除模板',
      content: '确定删除自定义模板「${t.name}」吗？',
      confirmText: '删除',
      destructive: true,
    );
    if (confirmed && context.mounted && t.id != null) {
      await context.read<TemplateProvider>().delete(t.id!);
    }
  }

  Future<void> _showActions(
      BuildContext context, TemplateProvider provider, StyleTemplate t) async {
    final action = await showIosActionSheet<String>(
      context,
      actions: const [
        IosSheetAction(value: 'edit', label: '编辑'),
        IosSheetAction(value: 'delete', label: '删除', destructive: true),
      ],
    );
    if (!context.mounted) return;
    if (action == 'edit') {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TemplateEditPage(template: t),
      ));
    } else if (action == 'delete') {
      await _confirmDelete(context, t);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TemplateProvider>();
    return IosPage(
      title: '模板',
      actions: [
        IosAddButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const TemplateEditPage(),
          )),
        ),
      ],
      children: [
        IosGroup(
          header: '内置风格',
          children: [
            for (var i = 0; i < provider.builtinCount; i++)
              IosRow(
                leading: Icon(CupertinoIcons.square_stack_3d_up,
                    size: 24, color: Ios.label3(context)),
                title: provider.builtinName(i),
                subtitle: provider.builtinContent(i),
                trailing: CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => TemplateEditPage(
                      initialName: '${provider.builtinName(i)}-自定义',
                      initialContent: provider.builtinContent(i),
                    ),
                  )),
                  child: Text('复制修改',
                      style:
                          TextStyle(fontSize: 15, color: Ios.accent(context))),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        IosGroup(
          header: '自定义模板',
          footer: provider.customs.isEmpty
              ? '还没有自定义模板。模板支持变量 {jd}（岗位描述）和 {resume}（简历内容）。'
              : null,
          children: [
            if (provider.customs.isEmpty)
              IosRow(
                title: '点击右上角 + 新建模板',
                titleColor: Ios.label3(context),
              )
            else
              for (final t in provider.customs)
                IosRow(
                  leading: Icon(CupertinoIcons.slider_horizontal_3,
                      size: 24, color: Ios.label3(context)),
                  title: t.name,
                  subtitle: t.content,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () => _showActions(context, provider, t),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(CupertinoIcons.ellipsis_circle,
                              size: 22, color: Ios.label3(context)),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(CupertinoIcons.chevron_right,
                          size: 16, color: Ios.label3(context)),
                    ],
                  ),
                  onTap: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => TemplateEditPage(template: t),
                  )),
                ),
          ],
        ),
      ],
    );
  }
}
