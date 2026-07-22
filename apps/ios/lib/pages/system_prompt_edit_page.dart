import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/system_prompt_provider.dart';
import '../ui/ios.dart';

/// 新建或编辑自定义系统提示词。
class SystemPromptEditPage extends StatefulWidget {
  final SystemPrompt? prompt;
  final String? initialName;
  final String? initialContent;

  const SystemPromptEditPage({
    super.key,
    this.prompt,
    this.initialName,
    this.initialContent,
  });

  @override
  State<SystemPromptEditPage> createState() => _SystemPromptEditPageState();
}

class _SystemPromptEditPageState extends State<SystemPromptEditPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _contentController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.prompt?.name ?? widget.initialName ?? '',
    );
    _contentController = TextEditingController(
      text: widget.prompt?.content ?? widget.initialContent ?? '',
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
    if (name.isEmpty || content.isEmpty) {
      showIosToast(context, '名称和系统提示词不能为空');
      return;
    }
    final provider = context.read<SystemPromptProvider>();
    if (widget.prompt?.id case final id?) {
      await provider.update(id, name, content);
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
        middle: Text(widget.prompt == null ? '新建系统提示词' : '编辑系统提示词'),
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
              IosTextField(controller: _nameController, hint: '名称，如：突出业务成果'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Ios.card(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '系统提示词用来定义 AI 的角色、判断标准和写作原则。'
                  '岗位 JD、简历、风格和「生成两版」的格式要求会由 App 自动补充，不需要重复粘贴。',
                  style: Ios.footnote(context),
                ),
              ),
              const SizedBox(height: 12),
              IosTextField(
                controller: _contentController,
                maxLines: null,
                minLines: 14,
                hint: '输入系统提示词',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
