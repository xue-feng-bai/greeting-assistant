import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/resume_provider.dart';
import '../services/file_import_service.dart';
import '../ui/ios.dart';
import 'resume_edit_page.dart';

/// 简历管理页：多份简历的增删改查、最近使用标记。
class ResumeListPage extends StatelessWidget {
  const ResumeListPage({super.key});

  Future<void> _importFile(BuildContext context) async {
    try {
      final result = await FileImportService.instance.pickAndExtract();
      if (result == null || !context.mounted) return;
      // 导入后进入编辑页确认名称与内容
      final defaultName = result.fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ResumeEditPage(
            initialName: defaultName,
            initialContent: result.text,
          ),
        ),
      );
    } catch (e) {
      if (context.mounted) showIosToast(context, '$e');
    }
  }

  void _addByText(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ResumeEditPage()));
  }

  Future<void> _showAddSheet(BuildContext context) async {
    final action = await showIosActionSheet<String>(
      context,
      title: '添加简历',
      actions: const [
        IosSheetAction(value: 'text', label: '粘贴 / 输入文本'),
        IosSheetAction(value: 'file', label: '导入 txt / pdf 文件'),
      ],
    );
    if (!context.mounted) return;
    if (action == 'text') {
      _addByText(context);
    } else if (action == 'file') {
      await _importFile(context);
    }
  }

  Future<void> _confirmDelete(BuildContext context, Resume resume) async {
    final confirmed = await showIosConfirm(
      context,
      title: '删除简历',
      content: '确定删除「${resume.name}」吗？',
      confirmText: '删除',
      destructive: true,
    );
    if (confirmed && context.mounted && resume.id != null) {
      await context.read<ResumeProvider>().delete(resume.id!);
    }
  }

  Future<void> _showActions(
    BuildContext context,
    ResumeProvider provider,
    Resume resume,
  ) async {
    final action = await showIosActionSheet<String>(
      context,
      actions: const [
        IosSheetAction(value: 'edit', label: '编辑'),
        IosSheetAction(value: 'use', label: '设为最近使用'),
        IosSheetAction(value: 'delete', label: '删除', destructive: true),
      ],
    );
    if (!context.mounted) return;
    switch (action) {
      case 'edit':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ResumeEditPage(resume: resume),
          ),
        );
      case 'use':
        if (resume.id != null) {
          await provider.markUsed(resume.id!);
          if (context.mounted) showIosToast(context, '已设为最近使用');
        }
      case 'delete':
        await _confirmDelete(context, resume);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ResumeProvider>();
    return IosPage(
      title: '简历',
      actions: [IosAddButton(onPressed: () => _showAddSheet(context))],
      children: [
        if (provider.resumes.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 120),
            child: Column(
              children: [
                Icon(
                  CupertinoIcons.doc_text,
                  size: 64,
                  color: Ios.label3(context),
                ),
                const SizedBox(height: 16),
                Text(
                  '还没有简历\n粘贴文本或导入 txt / pdf 文件添加',
                  textAlign: TextAlign.center,
                  style: Ios.subhead(
                    context,
                  ).copyWith(color: Ios.label2(context)),
                ),
              ],
            ),
          )
        else
          IosGroup(
            children: [
              for (final resume in provider.resumes)
                Builder(
                  builder: (context) {
                    final isLast = resume.id == provider.lastUsedId;
                    return IosRow(
                      leading: Icon(
                        isLast
                            ? CupertinoIcons.checkmark_circle_fill
                            : CupertinoIcons.doc_text,
                        color: isLast
                            ? Ios.accent(context)
                            : Ios.label3(context),
                        size: 24,
                      ),
                      title: resume.name,
                      subtitle:
                          '${resume.content.length} 字${isLast ? ' ｜ 最近使用' : ''}\n'
                          '${resume.content.replaceAll(RegExp(r'\s+'), ' ').substring(0, resume.content.length > 50 ? 50 : resume.content.length)}…',
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () =>
                                _showActions(context, provider, resume),
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                CupertinoIcons.ellipsis_circle,
                                size: 22,
                                color: Ios.label3(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            CupertinoIcons.chevron_right,
                            size: 16,
                            color: Ios.label3(context),
                          ),
                        ],
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ResumeEditPage(resume: resume),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
      ],
    );
  }
}
