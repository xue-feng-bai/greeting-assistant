import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/history_provider.dart';

/// 历史记录页：查看、复制、删除。
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  String _formatTime(int millis) {
    final t = DateTime.fromMillisecondsSinceEpoch(millis);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.month}月${t.day}日 ${two(t.hour)}:${two(t.minute)}';
  }

  Future<void> _copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已复制')));
    }
  }

  Future<void> _delete(BuildContext context, HistoryRecord record) async {
    if (record.id == null) return;
    await context.read<HistoryProvider>().delete(record.id!);
  }

  void _showDetail(BuildContext context, HistoryRecord record) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_formatTime(record.createdAt)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('岗位：${record.jdSummary}'),
              const SizedBox(height: 4),
              Text('简历：${record.resumeName} ｜ 风格：${record.styleName}'),
              const Divider(height: 20),
              SelectableText(record.result),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('关闭'),
          ),
          FilledButton(
            onPressed: () {
              _copy(context, record.result);
              Navigator.pop(dialogContext);
            },
            child: const Text('复制'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HistoryProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('历史记录')),
      body: provider.records.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history,
                      size: 64, color: Theme.of(context).colorScheme.outline),
                  const SizedBox(height: 16),
                  const Text('还没有生成记录'),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: provider.records.length,
              itemBuilder: (context, i) {
                final record = provider.records[i];
                return Card(
                  child: ListTile(
                    title: Text(
                      record.jdSummary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${_formatTime(record.createdAt)} ｜ ${record.styleName}\n${record.result}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    isThreeLine: true,
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) {
                        if (action == 'copy') {
                          _copy(context, record.result);
                        } else if (action == 'delete') {
                          _delete(context, record);
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'copy', child: Text('复制')),
                        PopupMenuItem(value: 'delete', child: Text('删除')),
                      ],
                    ),
                    onTap: () => _showDetail(context, record),
                  ),
                );
              },
            ),
    );
  }
}
