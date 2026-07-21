import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/resume_provider.dart';

/// 简历编辑页：新建或编辑一份简历（名称 + 纯文本内容）。
class ResumeEditPage extends StatefulWidget {
  final Resume? resume;
  final String? initialName;
  final String? initialContent;

  const ResumeEditPage({
    super.key,
    this.resume,
    this.initialName,
    this.initialContent,
  });

  @override
  State<ResumeEditPage> createState() => _ResumeEditPageState();
}

class _ResumeEditPageState extends State<ResumeEditPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _contentController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
        text: widget.resume?.name ?? widget.initialName ?? '');
    _contentController = TextEditingController(
        text: widget.resume?.content ?? widget.initialContent ?? '');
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
    if (name.isEmpty) {
      _toast('请填写简历名称');
      return;
    }
    if (content.length < 20) {
      _toast('简历内容太短了，请粘贴完整简历文本');
      return;
    }
    final provider = context.read<ResumeProvider>();
    final existing = widget.resume;
    if (existing?.id != null) {
      await provider.update(existing!.id!, name, content);
    } else {
      await provider.add(name, content);
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.resume == null ? '添加简历' : '编辑简历'),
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
              labelText: '简历名称',
              hintText: '如：后端简历-Java版',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _contentController,
            maxLines: null,
            minLines: 15,
            decoration: const InputDecoration(
              labelText: '简历内容（纯文本）',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
