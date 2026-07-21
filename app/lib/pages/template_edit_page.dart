import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/template_provider.dart';

/// 模板编辑页：新建或编辑自定义风格模板。
class TemplateEditPage extends StatefulWidget {
  final StyleTemplate? template;
  final String? initialName;
  final String? initialContent;

  const TemplateEditPage({
    super.key,
    this.template,
    this.initialName,
    this.initialContent,
  });

  @override
  State<TemplateEditPage> createState() => _TemplateEditPageState();
}

class _TemplateEditPageState extends State<TemplateEditPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _contentController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
        text: widget.template?.name ?? widget.initialName ?? '');
    _contentController = TextEditingController(
        text: widget.template?.content ?? widget.initialContent ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final content = _contentController.text.trim();
    if (name.isEmpty || content.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('名称和内容不能为空')));
      return;
    }
    final provider = context.read<TemplateProvider>();
    final existing = widget.template;
    if (existing?.id != null) {
      await provider.update(existing!.id!, name, content);
    } else {
      await provider.add(name, content);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.template == null ? '新建模板' : '编辑模板'),
        actions: [
          TextButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('保存'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: '模板名称',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                '用法说明：\n'
                '• 只写风格要求（如「幽默一点」）：会填入内置 Prompt 的风格位\n'
                '• 写完整 Prompt：可用变量 {jd}（岗位描述）、{resume}（简历内容）、{extra}（补充要求），将完全替换内置 Prompt',
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _contentController,
            maxLines: null,
            minLines: 10,
            decoration: const InputDecoration(
              labelText: '模板内容',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
