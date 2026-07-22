import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/db_helper.dart';

/// 历史记录状态。
class HistoryProvider extends ChangeNotifier {
  List<HistoryRecord> records = [];
  bool loaded = false;

  Future<void> load() async {
    records = await DbHelper.instance.getHistory();
    loaded = true;
    notifyListeners();
  }

  Future<void> add({
    required String jdSummary,
    required String resumeName,
    required String styleName,
    required String result,
  }) async {
    await DbHelper.instance.insertHistory(
      HistoryRecord(
        createdAt: DateTime.now().millisecondsSinceEpoch,
        jdSummary: jdSummary,
        resumeName: resumeName,
        styleName: styleName,
        result: result,
      ),
    );
    await load();
  }

  Future<void> delete(int id) async {
    await DbHelper.instance.deleteHistory(id);
    await load();
  }
}
