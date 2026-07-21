import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/resume_provider.dart';
import '../services/file_import_service.dart';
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
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ResumeEditPage(
          initialName: defaultName,
          initialContent: result.text,
        ),
      ));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  void _addByText(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const ResumeEditPage(),
    ));
  }

  Future<void> _confirmDelete(BuildContext context, Resume resume) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除简历'),
        content: Text('确定删除「${resume.name}」吗？'),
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
    if (confirmed == true && context.mounted && resume.id != null) {
      await context.read<ResumeProvider>().delete(resume.id!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ResumeProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('我的简历')),
      body: provider.resumes.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.description_outlined,
                        size: 64,
                        color: Theme.of(context).colorScheme.outline),
                    const SizedBox(height: 16),
                    const Text('还没有简历\n粘贴文本或导入 txt / pdf 文件添加',
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: provider.resumes.length,
              itemBuilder: (context, i) {
                final resume = provider.resumes[i];
                final isLast = resume.id == provider.lastUsedId;
                return Card(
                  child: ListTile(
                    leading: Icon(
                      isLast ? Icons.check_circle : Icons.description_outlined,
                      color: isLast
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    title: Text(resume.name),
                    subtitle: Text(
                      '${resume.content.length} 字'
                      '${isLast ? ' ｜ 最近使用' : ''}\n'
                      '${resume.content.replaceAll(RegExp(r'\s+'), ' ').substring(0, resume.content.length > 50 ? 50 : resume.content.length)}…',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    isThreeLine: true,
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        switch (action) {
                          case 'edit':
                            await Navigator.of(context)
                                .push(MaterialPageRoute<void>(
                              builder: (_) => ResumeEditPage(resume: resume),
                            ));
                          case 'use':
                            if (resume.id != null) {
                              await provider.markUsed(resume.id!);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text('已设为最近使用')));
                              }
                            }
                          case 'delete':
                            await _confirmDelete(context, resume);
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'edit', child: Text('编辑')),
                        PopupMenuItem(value: 'use', child: Text('设为最近使用')),
                        PopupMenuItem(value: 'delete', child: Text('删除')),
                      ],
                    ),
                    onTap: () => Navigator.of(context)
                        .push(MaterialPageRoute<void>(
                      builder: (_) => ResumeEditPage(resume: resume),
                    )),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          showModalBottomSheet<void>(
            context: context,
            builder: (sheetContext) => SafeArea(
              child: Wrap(
                children: [
                  ListTile(
                    leading: const Icon(Icons.edit_note),
                    title: const Text('粘贴 / 输入文本'),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _addByText(context);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.upload_file),
                    title: const Text('导入 txt / pdf 文件'),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _importFile(context);
                    },
                  ),
                ],
              ),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('添加简历'),
      ),
    );
  }
}
