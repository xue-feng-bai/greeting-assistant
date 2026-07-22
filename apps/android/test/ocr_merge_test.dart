import 'package:flutter_test/flutter_test.dart';
import 'package:greeting_assistant/services/ocr_service.dart';

void main() {
  test('合并相邻长截图 OCR 的重叠行', () {
    final merged = mergeOcrTexts([
      '岗位介绍\n职责一\n职责二\n任职要求',
      '职责二\n任职要求\n本科及以上\n3年经验',
    ]);
    expect(merged, '岗位介绍\n职责一\n职责二\n任职要求\n本科及以上\n3年经验');
  });

  test('完全重复的帧不会重复追加', () {
    expect(mergeOcrTexts(['A\nB', 'A\nB']), 'A\nB');
  });
}
