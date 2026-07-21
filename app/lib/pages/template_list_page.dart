import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/system_prompt_provider.dart';
import '../providers/template_provider.dart';
import '../ui/ios.dart';
import 'system_prompt_edit_page.dart';
import 'template_edit_page.dart';

enum _TemplateSection { style, systemPrompt }

/// 模板页：将「表达风格」与「系统提示词」分开管理。
class TemplateListPage extends StatefulWidget {
  const TemplateListPage({super.key});

  @override
  State<TemplateListPage> createState() => _TemplateListPageState();
}

class _TemplateListPageState extends State<TemplateListPage> {
  _TemplateSection _section = _TemplateSection.style;

  void _add() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _section == _TemplateSection.style
            ? const TemplateEditPage()
            : const SystemPromptEditPage(),
      ),
    );
  }

  Future<void> _deleteStyle(StyleTemplate template) async {
    final confirmed = await showIosConfirm(
      context,
      title: '删除风格',
      content: '确定删除「${template.name}」吗？',
      confirmText: '删除',
      destructive: true,
    );
    if (confirmed && mounted && template.id != null) {
      await context.read<TemplateProvider>().delete(template.id!);
    }
  }

  Future<void> _deletePrompt(SystemPrompt prompt) async {
    final confirmed = await showIosConfirm(
      context,
      title: '删除系统提示词',
      content: '确定删除「${prompt.name}」吗？',
      confirmText: '删除',
      destructive: true,
    );
    if (confirmed && mounted && prompt.id != null) {
      await context.read<SystemPromptProvider>().delete(prompt.id!);
    }
  }

  Future<void> _styleActions(StyleTemplate template) async {
    final action = await showIosActionSheet<String>(
      context,
      actions: const [
        IosSheetAction(value: 'edit', label: '编辑'),
        IosSheetAction(value: 'delete', label: '删除', destructive: true),
      ],
    );
    if (!mounted) return;
    if (action == 'edit') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TemplateEditPage(template: template),
        ),
      );
    } else if (action == 'delete') {
      await _deleteStyle(template);
    }
  }

  Future<void> _promptActions(SystemPrompt prompt) async {
    final action = await showIosActionSheet<String>(
      context,
      actions: const [
        IosSheetAction(value: 'edit', label: '编辑'),
        IosSheetAction(value: 'delete', label: '删除', destructive: true),
      ],
    );
    if (!mounted) return;
    if (action == 'edit') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SystemPromptEditPage(prompt: prompt),
        ),
      );
    } else if (action == 'delete') {
      await _deletePrompt(prompt);
    }
  }

  Widget _moreButton(VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: Builder(
        builder: (context) => Icon(
          CupertinoIcons.ellipsis_circle,
          size: 22,
          color: Ios.label3(context),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final styles = context.watch<TemplateProvider>();
    final prompts = context.watch<SystemPromptProvider>();
    return IosPage(
      title: '模板',
      actions: [IosAddButton(onPressed: _add)],
      children: [
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<_TemplateSection>(
            groupValue: _section,
            children: const {
              _TemplateSection.style: Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text('表达风格'),
              ),
              _TemplateSection.systemPrompt: Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text('系统提示词'),
              ),
            },
            onValueChanged: (value) {
              if (value != null) setState(() => _section = value);
            },
          ),
        ),
        const SizedBox(height: 20),
        if (_section == _TemplateSection.style) ...[
          IosGroup(
            header: '内置风格',
            children: [
              for (var i = 0; i < styles.builtinCount; i++)
                IosRow(
                  leading: Icon(
                    CupertinoIcons.square_stack_3d_up,
                    size: 24,
                    color: Ios.label3(context),
                  ),
                  title: styles.builtinName(i),
                  subtitle: styles.builtinContent(i),
                  trailing: CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TemplateEditPage(
                          initialName: '${styles.builtinName(i)}-自定义',
                          initialContent: styles.builtinContent(i),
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
            header: '自定义风格',
            footer: styles.customs.isEmpty
                ? '只需描述语气和表达方式，如「简洁、专业、更像真人聊天」。'
                : null,
            children: styles.customs.isEmpty
                ? [const IosRow(title: '点击右上角 + 新建风格')]
                : [
                    for (final style in styles.customs)
                      IosRow(
                        title: style.name,
                        subtitle: style.content,
                        trailing: _moreButton(() => _styleActions(style)),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => TemplateEditPage(template: style),
                          ),
                        ),
                      ),
                  ],
          ),
        ] else ...[
          IosGroup(
            header: '默认选项',
            footer: '在生成页选中后会记住，下次自动继续使用。',
            children: [
              IosRow(
                leading: Icon(
                  CupertinoIcons.sparkles,
                  color: Ios.accent(context),
                ),
                title: prompts.builtinName(0),
                subtitle: '强调真实匹配、具体经历与自然沟通，一次生成两个差异版本。',
                trailing: CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SystemPromptEditPage(
                        initialName: '我的求职顾问',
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
            header: '自定义系统提示词',
            footer: prompts.customs.isEmpty
                ? '可定义 AI 的角色、匹配标准、写作原则与禁用表达。'
                : null,
            children: prompts.customs.isEmpty
                ? [const IosRow(title: '点击右上角 + 新建系统提示词')]
                : [
                    for (final prompt in prompts.customs)
                      IosRow(
                        title: prompt.name,
                        subtitle: prompt.content,
                        trailing: _moreButton(() => _promptActions(prompt)),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                SystemPromptEditPage(prompt: prompt),
                          ),
                        ),
                      ),
                  ],
          ),
        ],
      ],
    );
  }
}
