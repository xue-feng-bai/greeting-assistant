import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// 简历文件导入服务：支持 txt / pdf，docx 提示用户转换。
class FileImportService {
  FileImportService._();
  static final FileImportService instance = FileImportService._();

  /// 弹出文件选择器并解析为纯文本。
  /// 返回 (文件名, 文本内容)；用户取消返回 null；不支持的格式抛异常。
  Future<({String fileName, String text})?> pickAndExtract() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'pdf', 'docx', 'md'],
      withData: false,
    );
    if (result == null || result.files.isEmpty) return null;

    final file = result.files.single;
    final path = file.path;
    if (path == null) {
      throw Exception('无法读取文件路径');
    }
    final ext = (file.extension ?? '').toLowerCase();
    final fileName = file.name;

    switch (ext) {
      case 'txt':
      case 'md':
        return (fileName: fileName, text: await File(path).readAsString());
      case 'pdf':
        return (fileName: fileName, text: await _extractPdf(path));
      case 'docx':
        throw Exception('暂不支持直接解析 docx，请先在电脑上将简历另存为 txt 或 pdf 再导入');
      default:
        throw Exception('不支持的文件格式：.$ext，仅支持 txt / pdf');
    }
  }

  Future<String> _extractPdf(String path) async {
    final bytes = await File(path).readAsBytes();
    final document = PdfDocument(inputBytes: bytes);
    try {
      final extractor = PdfTextExtractor(document);
      final buffer = StringBuffer();
      for (var i = 0; i < document.pages.count; i++) {
        buffer.writeln(extractor.extractText(startPageIndex: i));
      }
      final text = buffer.toString().trim();
      if (text.isEmpty) {
        throw Exception('未能从 PDF 中提取到文字（可能是扫描件图片），请改用 txt 或文字版 PDF');
      }
      return text;
    } finally {
      document.dispose();
    }
  }
}
