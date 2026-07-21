import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/history_provider.dart';
import '../ui/ios.dart';

/// 历史记录页：查看、复制、删除。
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  String _formatTime(int millis) {
    final t = DateTime.fromMillisecondsSinceEpoch(millis);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.month}月${t.day}日 ${two(t.hour)}:${two(t.minute)}';
  }

  String _title(HistoryRecord record) {
    if (record.jobTitle case final title? when title.isNotEmpty) return title;
    if (record.summaryStatus == 'pending') return '正在整理岗位信息…';
    return record.jdSummary;
  }

  String? _identityLine(HistoryRecord record) {
    final parts = <String>[
      if (record.companyName case final company? when company.isNotEmpty)
        company,
      if (record.recruiterName case final recruiter? when recruiter.isNotEmpty)
        '联系人：$recruiter',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Future<void> _copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) showIosToast(context, '已复制');
  }

  Future<void> _delete(BuildContext context, HistoryRecord record) async {
    if (record.id == null) return;
    await context.read<HistoryProvider>().delete(record.id!);
  }

  Future<void> _showActions(BuildContext context, HistoryRecord record) async {
    final action = await showIosActionSheet<String>(
      context,
      actions: const [
        IosSheetAction(value: 'copy', label: '复制'),
        IosSheetAction(value: 'delete', label: '删除', destructive: true),
      ],
    );
    if (!context.mounted) return;
    if (action == 'copy') {
      await _copy(context, record.result);
    } else if (action == 'delete') {
      await _delete(context, record);
    }
  }

  void _showDetail(BuildContext context, HistoryRecord record) {
    showCupertinoDialog<void>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: Text(_title(record)),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.45,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (record.jobSummary case final summary?
                    when summary.isNotEmpty) ...[
                  Text(summary),
                  const SizedBox(height: 6),
                ],
                if (_identityLine(record) case final identity?) ...[
                  Text(identity),
                  const SizedBox(height: 4),
                ],
                Text('生成时间：${_formatTime(record.createdAt)}'),
                const SizedBox(height: 4),
                Text('使用简历：${record.resumeName}'),
                const SizedBox(height: 4),
                Text('系统提示词：${record.promptName}'),
                if (record.summaryStatus == 'pending') ...[
                  const SizedBox(height: 4),
                  const Text('岗位信息正在后台整理'),
                ],
                const SizedBox(height: 10),
                const Text('生成的打招呼语：'),
                const SizedBox(height: 4),
                SelectableText(record.result),
              ],
            ),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('关闭'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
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
    return IosPage(
      title: '历史',
      children: [
        if (provider.records.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 120),
            child: Column(
              children: [
                Icon(
                  CupertinoIcons.clock,
                  size: 64,
                  color: Ios.label3(context),
                ),
                const SizedBox(height: 16),
                Text(
                  '还没有生成记录',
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
              for (final record in provider.records)
                IosRow(
                  title: _title(record),
                  subtitle: [
                    [
                      ?_identityLine(record),
                      _formatTime(record.createdAt),
                    ].join(' · '),
                    record.result,
                  ].join('\n'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () => _showActions(context, record),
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
                  onTap: () => _showDetail(context, record),
                ),
            ],
          ),
      ],
    );
  }
}
