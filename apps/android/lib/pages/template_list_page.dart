import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/system_prompt_provider.dart';
import '../ui/ios.dart';
import 'system_prompt_edit_page.dart';

/// 系统提示词管理页：一个内置推荐版本 + 多个用户自定义版本。
class TemplateListPage extends StatelessWidget {
  const TemplateListPage({super.key});

  Future<void> _deletePrompt(BuildContext context, SystemPrompt prompt) async {
    final confirmed = await showIosConfirm(
      context,
      title: '删除系统提示词',
      content: '确定删除「${prompt.name}」吗？',
      confirmText: '删除',
      destructive: true,
    );
    if (confirmed && context.mounted && prompt.id != null) {
      await context.read<SystemPromptProvider>().delete(prompt.id!);
    }
  }

  Future<void> _showActions(BuildContext context, SystemPrompt prompt) async {
    final action = await showIosActionSheet<String>(
      context,
      actions: const [
        IosSheetAction(value: 'edit', label: '编辑'),
        IosSheetAction(value: 'delete', label: '删除', destructive: true),
      ],
    );
    if (!context.mounted) return;
    if (action == 'edit') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SystemPromptEditPage(prompt: prompt),
        ),
      );
    } else if (action == 'delete') {
      await _deletePrompt(context, prompt);
    }
  }

  Widget _moreButton(BuildContext context, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            CupertinoIcons.ellipsis_circle,
            size: 22,
            color: Ios.label3(context),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final prompts = context.watch<SystemPromptProvider>();
    return IosPage(
      title: '系统提示词',
      actions: [
        IosAddButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const SystemPromptEditPage(),
            ),
          ),
        ),
      ],
      children: [
        IosGroup(
          header: '默认选项',
          footer: '在生成页选中后会自动记住，下次继续使用。',
          children: [
            IosRow(
              leading: Icon(
                CupertinoIcons.sparkles,
                color: Ios.accent(context),
              ),
              title: prompts.builtinName(0),
              subtitle: '优先把最强的真实匹配证据放进会话列表前 20 字。',
              trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SystemPromptEditPage(
                      initialName: '我的前20字高匹配',
                      initialContent: prompts.builtinContent(0),
                    ),
                  ),
                ),
                child: const Text('复制修改'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        IosGroup(
          header: '自定义版本',
          footer: prompts.customs.isEmpty
              ? '可保存多个版本，分别定义开场重点、判断标准和禁用表达。'
              : null,
          children: prompts.customs.isEmpty
              ? [const IosRow(title: '点击右上角 + 新建系统提示词')]
              : [
                  for (final prompt in prompts.customs)
                    IosRow(
                      title: prompt.name,
                      subtitle: prompt.content,
                      trailing: _moreButton(
                        context,
                        () => _showActions(context, prompt),
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SystemPromptEditPage(prompt: prompt),
                        ),
                      ),
                    ),
                ],
        ),
      ],
    );
  }
}
