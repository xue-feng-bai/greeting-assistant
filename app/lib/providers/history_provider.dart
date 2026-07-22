import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/db_helper.dart';
import '../services/diagnostic_logger.dart';

/// 历史记录状态。
class HistoryProvider extends ChangeNotifier {
  List<HistoryRecord> records = [];
  bool loaded = false;

  Future<void> load() async {
    final stopwatch = Stopwatch()..start();
    try {
      records = await DbHelper.instance.getHistory();
      loaded = true;
      DiagnosticLogger.instance.debug('history.load.completed', {
        'record_count': records.length,
        'elapsed_ms': stopwatch.elapsedMilliseconds,
      });
      notifyListeners();
    } catch (error, stack) {
      DiagnosticLogger.instance.error(
        'history.load.failure',
        fields: {'elapsed_ms': stopwatch.elapsedMilliseconds},
        error: error,
        stackTrace: stack,
      );
      rethrow;
    }
  }

  Future<int> add({
    required String jdSummary,
    required String resumeName,
    required String promptName,
    required String result,
  }) async {
    final id = await DbHelper.instance.insertHistory(
      HistoryRecord(
        createdAt: DateTime.now().millisecondsSinceEpoch,
        jdSummary: jdSummary,
        resumeName: resumeName,
        promptName: promptName,
        result: result,
      ),
    );
    await load();
    return id;
  }

  Future<void> updateMetadata(
    int id, {
    String? jobTitle,
    String? jobSummary,
    String? companyName,
    String? recruiterName,
  }) async {
    await DbHelper.instance.updateHistoryMetadata(
      id,
      jobTitle: jobTitle,
      jobSummary: jobSummary,
      companyName: companyName,
      recruiterName: recruiterName,
      summaryStatus: 'completed',
    );
    await load();
  }

  Future<void> markSummaryFailed(int id) async {
    await DbHelper.instance.updateHistoryMetadata(id, summaryStatus: 'failed');
    DiagnosticLogger.instance.warning('history.summary.status_failed', {
      'history_id': id,
    });
    await load();
  }

  Future<void> delete(int id) async {
    await DbHelper.instance.deleteHistory(id);
    DiagnosticLogger.instance.info('history.record.deleted', {
      'history_id': id,
    });
    await load();
  }
}
