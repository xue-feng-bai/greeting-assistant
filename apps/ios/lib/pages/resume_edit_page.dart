import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/resume_provider.dart';
import '../ui/ios.dart';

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
      text: widget.resume?.name ?? widget.initialName ?? '',
    );
    _contentController = TextEditingController(
      text: widget.resume?.content ?? widget.initialContent ?? '',
    );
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
      showIosToast(context, '请填写简历名称');
      return;
    }
    if (content.length < 20) {
      showIosToast(context, '简历内容太短了，请粘贴完整简历文本');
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

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: Ios.bg(context),
      navigationBar: CupertinoNavigationBar(
        middle: Text(widget.resume == null ? '添加简历' : '编辑简历'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
          onPressed: _save,
          child: Text(
            '保存',
            style: TextStyle(
              color: Ios.accent(context),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              IosTextField(
                controller: _nameController,
                hint: '简历名称，如：后端简历-Java版',
              ),
              const SizedBox(height: 12),
              IosTextField(
                controller: _contentController,
                maxLines: null,
                minLines: 15,
                hint: '简历内容（纯文本）',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
